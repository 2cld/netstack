# Bare-Metal Disaster Recovery (BMDR) Runbook: Linux SSH, PostgreSQL & systemd

This runbook implements an automated, idempotent, point-in-time aware Bare-Metal Disaster Recovery (BMDR) pipeline for a Dockerized website using **PostgreSQL**, **Restic over SFTP/SSH**, and **systemd**.

---

## 1. Host Directory Layout

Enforce a clean separation between declarative service definitions, persistent data state, and secrets on the bare-metal host:

```text
/srv/app/
├── repo/                  # Git checkout (docker-compose.yml, proxy/tunnel configs)
├── state/                 # Persistent application data (bind-mounted into containers)
│   ├── uploads/           # Static media and user uploads
│   └── db-dumps/          # Atomic PostgreSQL dumps (pg_dump)
└── secrets/               # Environment files (.env, restic-password, ssh-key)
    ├── .env
    ├── restic.pass
    └── bmdr_ed25519
```

### Example `docker-compose.yml` (`/srv/app/repo/docker-compose.yml`)

```yaml
services:
  db:
    image: postgres:16-alpine
    restart: unless-stopped
    env_file:
      - /srv/app/secrets/.env
    volumes:
      - pgdata:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U $${POSTGRES_USER} -d $${POSTGRES_DB}"]
      interval: 5s
      timeout: 5s
      retries: 10

  web:
    image: your-registry/website:latest
    restart: unless-stopped
    depends_on:
      db:
        condition: service_healthy
    env_file:
      - /srv/app/secrets/.env
    volumes:
      - /srv/app/state/uploads:/app/uploads
    ports:
      - "127.0.0.1:8080:8080"

volumes:
  pgdata:
```

> **Why `pgdata` is a local volume while `db-dumps/` is backed up:** Backing up live PostgreSQL data files risks page-level corruption during active writes. Dumping via `pg_dump` into `/srv/app/state/db-dumps/` creates a transactionally consistent snapshot that Restic captures alongside `/srv/app/state/uploads/`.

---

## 2. Automated Backup Script (`/usr/local/sbin/bmdr-backup.sh`)

This script dumps PostgreSQL, reads the current Git commit SHA of `/srv/app/repo`, tags the Restic snapshot with `commit:<SHA>`, pushes to the remote Linux SSH target via SFTP, and prunes old snapshots.

```bash
#!/usr/bin/env bash
set -euo pipefail

APP_DIR="/srv/app"
REPO_DIR="${APP_DIR}/repo"
STATE_DIR="${APP_DIR}/state"
DUMP_DIR="${STATE_DIR}/db-dumps"
SECRETS_DIR="${APP_DIR}/secrets"

# Load database credentials (POSTGRES_USER, POSTGRES_DB)
set -a
source "${SECRETS_DIR}/.env"
set +a

# Restic SFTP configuration
export RESTIC_REPOSITORY="sftp:bmdr-backup@backup.example.com:/backups/website"
export RESTIC_PASSWORD_FILE="${SECRETS_DIR}/restic.pass"
export RESTIC_SFTP_COMMAND="ssh -i ${SECRETS_DIR}/bmdr_ed25519 -o StrictHostKeyChecking=accept-new -p 22 bmdr-backup@backup.example.com -s sftp"

mkdir -p "${DUMP_DIR}"

# 1. Capture current infrastructure Git commit SHA
GIT_SHA=$(git -C "${REPO_DIR}" rev-parse --short HEAD)
echo "[$(date -Is)] Starting BMDR backup for commit:${GIT_SHA}"

# 2. Create consistent PostgreSQL dump (overwrites latest dump; Restic deduplicates history)
docker compose -f "${REPO_DIR}/docker-compose.yml" exec -T db   pg_dump -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" --format=custom --file=/tmp/app.dump

docker cp "$(docker compose -f "${REPO_DIR}/docker-compose.yml" ps -q db):/tmp/app.dump" "${DUMP_DIR}/app.dump"
docker compose -f "${REPO_DIR}/docker-compose.yml" exec -T db rm -f /tmp/app.dump

# 3. Push point-in-time snapshot tagged with Git SHA to Linux SSH target
restic backup "${STATE_DIR}"   --tag "bmdr"   --tag "commit:${GIT_SHA}"

# 4. Enforce retention policy (keep 24 hourly, 14 daily, 8 weekly, 6 monthly)
restic forget   --tag "bmdr"   --keep-hourly 24   --keep-daily 14   --keep-weekly 8   --keep-monthly 6   --prune

echo "[$(date -Is)] Backup completed successfully (commit:${GIT_SHA})"
```

Make the script executable:

```bash
chmod 700 /usr/local/sbin/bmdr-backup.sh
```

---

## 3. systemd Service and Timer Units

### `/etc/systemd/system/bmdr-backup.service`

```ini
[Unit]
Description=BMDR Point-in-Time Backup (PostgreSQL + Restic over SSH)
After=docker.service network-online.target
Requires=docker.service
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/bmdr-backup.sh
Nice=10
IOSchedulingClass=best-effort
IOSchedulingPriority=7
```

### `/etc/systemd/system/bmdr-backup.timer`

```ini
[Unit]
Description=Run BMDR Backup every 6 hours

[Timer]
OnCalendar=00/6:00:00
RandomizedDelaySec=5m
Persistent=true

[Install]
WantedBy=timers.target
```

Enable and verify the timer:

```bash
systemctl daemon-reload
systemctl enable --now bmdr-backup.timer
systemctl list-timers bmdr-backup.timer
```

---

## 4. Idempotent Bare-Metal Restore Script (`/usr/local/sbin/bmdr-restore.sh`)

Run this script on a clean bare-metal host (after placing `/srv/app/secrets/` in position) to restore either the `latest` snapshot or a specific Restic snapshot ID. It inspects the snapshot's `commit:<SHA>` tag, checks out the matching service code in Git, restores `/srv/app/state`, hydrates PostgreSQL, and launches the stack.

```bash
#!/usr/bin/env bash
set -euo pipefail

SNAPSHOT_ID="${1:-latest}"
GIT_REPO_URL="git@github.com:your-org/website-infra.git"

APP_DIR="/srv/app"
REPO_DIR="${APP_DIR}/repo"
STATE_DIR="${APP_DIR}/state"
SECRETS_DIR="${APP_DIR}/secrets"

# Verify prerequisites and secrets
for req in docker git restic jq; do
  command -v "${req}" >/dev/null 2>&1 || { echo "Missing dependency: ${req}"; exit 1; }
done

for secret in "${SECRETS_DIR}/.env" "${SECRETS_DIR}/restic.pass" "${SECRETS_DIR}/bmdr_ed25519"; do
  [[ -f "${secret}" ]] || { echo "Missing secret file: ${secret}"; exit 1; }
done

set -a
source "${SECRETS_DIR}/.env"
set +a

export RESTIC_REPOSITORY="sftp:bmdr-backup@backup.example.com:/backups/website"
export RESTIC_PASSWORD_FILE="${SECRETS_DIR}/restic.pass"
export RESTIC_SFTP_COMMAND="ssh -i ${SECRETS_DIR}/bmdr_ed25519 -o StrictHostKeyChecking=accept-new -p 22 bmdr-backup@backup.example.com -s sftp"

# 1. Resolve snapshot ID and extract matching commit:<SHA> tag
SNAP_JSON=$(restic snapshots "${SNAPSHOT_ID}" --tag "bmdr" --json)
RESOLVED_ID=$(echo "${SNAP_JSON}" | jq -r '.[0].short_id')
COMMIT_TAG=$(echo "${SNAP_JSON}" | jq -r '.[0].tags[] | select(startswith("commit:"))' | head -n1)
TARGET_SHA="${COMMIT_TAG#commit:}"

if [[ -z "${RESOLVED_ID}" || "${RESOLVED_ID}" == "null" || -z "${TARGET_SHA}" ]]; then
  echo "Error: Could not resolve snapshot or commit tag for '${SNAPSHOT_ID}'"
  exit 1
fi

echo "[$(date -Is)] Restoring snapshot ${RESOLVED_ID} paired with Git commit ${TARGET_SHA}"

# 2. Tear down any partial stack cleanly (idempotency guard)
if [[ -f "${REPO_DIR}/docker-compose.yml" ]]; then
  docker compose -f "${REPO_DIR}/docker-compose.yml" down --volumes --remove-orphans || true
fi

# 3. Clone or reset declarative service repo to the exact point-in-time commit
if [[ ! -d "${REPO_DIR}/.git" ]]; then
  rm -rf "${REPO_DIR}"
  git clone "${GIT_REPO_URL}" "${REPO_DIR}"
fi
git -C "${REPO_DIR}" fetch --all --tags
git -C "${REPO_DIR}" checkout --force "${TARGET_SHA}"

# 4. Wipe existing state directory and restore point-in-time snapshot
rm -rf "${STATE_DIR}"
mkdir -p "${STATE_DIR}"
restic restore "${RESOLVED_ID}" --target /

# 5. Start PostgreSQL first and wait for healthcheck
docker compose -f "${REPO_DIR}/docker-compose.yml" up -d db
echo "Waiting for PostgreSQL to become healthy..."
until [[ "$(docker inspect -f '{{.State.Health.Status}}' "$(docker compose -f "${REPO_DIR}/docker-compose.yml" ps -q db)")" == "healthy" ]]; do
  sleep 2
done

# 6. Hydrate PostgreSQL from restored custom-format dump
docker cp "${STATE_DIR}/db-dumps/app.dump" "$(docker compose -f "${REPO_DIR}/docker-compose.yml" ps -q db):/tmp/app.dump"
docker compose -f "${REPO_DIR}/docker-compose.yml" exec -T db   pg_restore -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" --clean --if-exists --no-owner /tmp/app.dump
docker compose -f "${REPO_DIR}/docker-compose.yml" exec -T db rm -f /tmp/app.dump

# 7. Start full application stack and run local smoke test
docker compose -f "${REPO_DIR}/docker-compose.yml" up -d --remove-orphans
sleep 3
curl -fsS http://127.0.0.1:8080/ >/dev/null

echo "[$(date -Is)] BMDR restore complete (Snapshot: ${RESOLVED_ID}, Commit: ${TARGET_SHA})"
```

---

## 5. Quick Reference: Running a BMDR Test

1. **List available point-in-time recovery points:**
   ```bash
   restic snapshots --tag bmdr
   ```
2. **Trigger a manual backup before testing:**
   ```bash
   systemctl start bmdr-backup.service
   journalctl -u bmdr-backup.service -n 30
   ```
3. **Restore latest state on a clean host:**
   ```bash
   /usr/local/sbin/bmdr-restore.sh latest
   ```
4. **Restore a specific historical point in time:**
   ```bash
   /usr/local/sbin/bmdr-restore.sh a1b2c3d4
   ```
