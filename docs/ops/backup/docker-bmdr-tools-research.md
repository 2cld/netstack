# Docker Bare-Metal Disaster Recovery (BMDR): Backup & Storage Tools Research

In a **point-in-time aware Bare-Metal Disaster Recovery (BMDR)** architecture, separating ephemeral compute from persistent state requires tools that provide atomic consistency, immutable point-in-time history, and idempotent restoration.

This guide evaluates **Restic**, **BorgBackup**, **ZFS**, and **Rsync**, alongside concrete backup and restore examples targeting an off-site repository (such as an S3-compatible bucket or a TrueNAS/Linux SSH server).

---

## 1. Tool Comparison for Docker BMDR

| Tool | Primary Strength | Point-in-Time History | Encryption & Off-Site | Best Role in Your BMDR Setup |
| :--- | :--- | :--- | :--- | :--- |
| **Restic** | Cloud/S3 native, single static binary, metadata tags | Yes (immutable snapshots) | Built-in AES-256; supports S3, B2, SFTP, REST | **Top all-around choice** for automated, Git-tagged off-site DR restores. |
| **BorgBackup** | Extreme deduplication & compression speed | Yes (immutable archives) | Built-in; requires SSH/Borg server | **Best for SSH/NAS targets** where storage efficiency and speed matter most. |
| **ZFS** | Atomic, zero-downtime local snapshots & replication | Yes (filesystem snapshots) | Native dataset encryption; requires ZFS on both ends | **Best local consistency layer** (or bare-metal replication to a ZFS/TrueNAS server). |
| **Rsync** | Simple, universal file mirroring | **No** (mirrors current state only unless scripted) | None (relies on SSH transport) | **Not ideal alone** for point-in-time DR; useful only for staging or flat mirrors. |

---

## 2. Deep Dive: How Each Tool Fits BMDR

### Restic (Best Overall for Automated BMDR)
Restic is distributed as a single, dependency-free static binary, making bare-metal bootstrapping trivial on a freshly wiped Linux host.
* **Git-Tagged Point-in-Time Snapshots:** Every backup creates an immutable snapshot. Tagging snapshots with the active Git commit hash (`--tag commit:<SHA>`) lets DR automation query snapshots in JSON (`restic snapshots --json`) and pair the exact infrastructure code with its matching data state.
* **Idempotent Restores:** Running `restic restore <snapshot-id> --target /srv/app/state` cleanly populates the target directory without duplicating state.
* **Broad Storage Support:** Works natively with S3-compatible object storage (AWS S3, Backblaze B2, MinIO), SFTP, or REST servers without needing custom server-side daemons.

### BorgBackup (Best for SSH / Linux NAS Repositories)
Borg excels at high-speed chunk-level deduplication and compression over SSH, making it ideal when backing up to a dedicated Linux server or NAS.
* **Point-in-Time Archives:** Stores every backup run as a named, deduplicated archive (e.g., `repo::2026-11-29_commit-a1b2c3d`).
* **FUSE Mountable Archives:** Allows mounting any historical archive as a read-only filesystem (`borg mount`) during a DR drill to inspect files or extract a single database dump without performing a full restore.
* **Trade-off:** Relies on Python and shared libraries (which can introduce version friction during minimal bare-metal OS recovery) and requires SSH access rather than native S3 APIs.

### ZFS (Best for Local Atomic Consistency & Block Replication)
Placing `/srv/app/state` on a ZFS dataset solves the challenge of capturing a crash-consistent state across database dumps and uploaded media simultaneously without stopping containers.
* **Zero-Downtime Snapshots:** `zfs snapshot pool/appstate@snap-name` freezes the dataset instantaneously. Restic or Borg can then back up from the read-only `.zfs/snapshot/` directory while the live site continues serving traffic.
* **Block-Level Replication (`zfs send | zfs receive`):** Replicates incremental snapshots directly to an off-site ZFS host (such as TrueNAS) with end-to-end checksum verification.
* **Trade-off:** Requires ZFS kernel modules on both source and target hosts, adding complexity to the initial bare-metal OS bootstrap compared to standard `ext4` + Restic.

### Rsync (Good Utility, Weak Point-in-Time Engine)
`rsync` synchronizes directory trees efficiently by transferring only changed blocks, but it lacks native point-in-time semantics:
* **No Native History:** By default, `rsync` overwrites destination files in place. Silent corruption or ransomware on the host will overwrite your good backup on the next sync.
* **Workarounds Add Fragility:** Simulating snapshots via `--link-dest` lacks built-in encryption, repository integrity checks (`check`/`scrub`), and metadata tagging.

---

## 3. Concrete Examples by Storage Target

All examples below assume the standardized host layout:
```text
/srv/app/
├── repo/                  # Git repository (docker-compose.yml, proxy configs)
├── state/                 # Persistent application state (bind-mounted)
│   ├── uploads/           # Static media/uploads
│   └── db-dumps/          # Consistent database dumps (e.g., pg_dump)
└── secrets/               # Encrypted environment secrets
```

---

### Scenario A: Restic with S3-Compatible Storage (Backblaze B2 / AWS S3 / MinIO)

#### 1. Backup Script (`/usr/local/bin/bmdr-backup-restic.sh`)
Captures a consistent PostgreSQL dump, reads the active Git commit hash, and pushes a tagged snapshot to S3.

```bash
#!/usr/bin/env bash
set -euo pipefail

export RESTIC_REPOSITORY="s3:https://s3.us-west-004.backblazeb2.com/my-bmdr-bucket"
export RESTIC_PASSWORD_FILE="/srv/app/secrets/restic-pass"
export AWS_ACCESS_KEY_ID="your-key-id"
export AWS_SECRET_ACCESS_KEY="your-secret-key"

GIT_SHA=$(git -C /srv/app/repo rev-parse --short HEAD)

# 1. Create a consistent point-in-time database dump
docker exec app-db pg_dump -U appuser -Fc appdb > /srv/app/state/db-dumps/appdb.dump

# 2. Back up state directory tagged with the exact Git commit
restic backup /srv/app/state \
  --tag "bmdr" \
  --tag "commit:${GIT_SHA}"

# 3. Prune old snapshots according to retention policy
restic forget --tag "bmdr" \
  --keep-hourly 24 \
  --keep-daily 7 \
  --keep-weekly 4 \
  --prune
```

#### 2. Point-in-Time Bare-Metal Restore (`/usr/local/bin/bmdr-restore-restic.sh`)
Restores a specific snapshot ID (or `"latest"`), checks out the matching Git commit from the snapshot's metadata tag, and brings up the stack idempotently.

```bash
#!/usr/bin/env bash
set -euo pipefail

SNAPSHOT_ID="${1:-latest}"
export RESTIC_REPOSITORY="s3:https://s3.us-west-004.backblazeb2.com/my-bmdr-bucket"
export RESTIC_PASSWORD_FILE="/srv/app/secrets/restic-pass"
export AWS_ACCESS_KEY_ID="your-key-id"
export AWS_SECRET_ACCESS_KEY="your-secret-key"

# 1. Extract the matching Git commit tag from the target snapshot
GIT_SHA=$(restic snapshots "$SNAPSHOT_ID" --json | jq -r '.[0].tags[] | select(startswith("commit:")) | sub("commit:"; "")')

if [ -z "$GIT_SHA" ]; then
  echo "Error: No commit tag found on snapshot $SNAPSHOT_ID"
  exit 1
fi

echo "Restoring infrastructure at commit $GIT_SHA and data snapshot $SNAPSHOT_ID..."

# 2. Check out the exact matching service definition in Git
git -C /srv/app/repo fetch --all
git -C /srv/app/repo checkout --force "$GIT_SHA"

# 3. Clean existing state and restore point-in-time data
rm -rf /srv/app/state/*
restic restore "$SNAPSHOT_ID" --target /

# 4. Hydrate database before starting the web application
docker compose -f /srv/app/repo/docker-compose.yml up -d db
until docker exec app-db pg_isready -U appuser; do sleep 2; done
docker exec -i app-db pg_restore -U appuser -d appdb --clean --if-exists < /srv/app/state/db-dumps/appdb.dump

# 5. Start full stack
docker compose -f /srv/app/repo/docker-compose.yml up -d --remove-orphans
```

---

### Scenario B: BorgBackup with an Off-Site Linux / NAS SSH Target

#### 1. Backup Script (`/usr/local/bin/bmdr-backup-borg.sh`)
Uses archive naming (`{now}_{commit}`) to encode both timestamp and Git revision directly into the Borg archive name.

```bash
#!/usr/bin/env bash
set -euo pipefail

export BORG_REPO="ssh://backupuser@nas.example.net:22/mnt/pool/backups/app-bmdr"
export BORG_PASSCOMMAND="cat /srv/app/secrets/borg-pass"

GIT_SHA=$(git -C /srv/app/repo rev-parse --short HEAD)
TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%SZ)
ARCHIVE_NAME="${TIMESTAMP}_commit-${GIT_SHA}"

# 1. Dump database consistently
docker exec app-db pg_dump -U appuser -Fc appdb > /srv/app/state/db-dumps/appdb.dump

# 2. Create deduplicated, compressed point-in-time archive
borg create --stats --compression zstd,6 \
  "${BORG_REPO}::${ARCHIVE_NAME}" \
  /srv/app/state

# 3. Prune old archives
borg prune --list --keep-daily=7 --keep-weekly=4 --keep-monthly=6 "$BORG_REPO"
borg compact "$BORG_REPO"
```

#### 2. Point-in-Time Bare-Metal Restore (`/usr/local/bin/bmdr-restore-borg.sh`)

```bash
#!/usr/bin/env bash
set -euo pipefail

ARCHIVE_NAME="${1:?Usage: $0 <archive-name>}"
export BORG_REPO="ssh://backupuser@nas.example.net:22/mnt/pool/backups/app-bmdr"
export BORG_PASSCOMMAND="cat /srv/app/secrets/borg-pass"

# 1. Parse Git commit hash from archive name (format: TIMESTAMP_commit-SHA)
GIT_SHA="${ARCHIVE_NAME##*_commit-}"

git -C /srv/app/repo fetch --all
git -C /srv/app/repo checkout --force "$GIT_SHA"

# 2. Extract archive to root (Borg strips leading slash on creation)
rm -rf /srv/app/state/*
cd /
borg extract "${BORG_REPO}::${ARCHIVE_NAME}"

# 3. Hydrate database and launch services
docker compose -f /srv/app/repo/docker-compose.yml up -d db
until docker exec app-db pg_isready -U appuser; do sleep 2; done
docker exec -i app-db pg_restore -U appuser -d appdb --clean --if-exists < /srv/app/state/db-dumps/appdb.dump

docker compose -f /srv/app/repo/docker-compose.yml up -d --remove-orphans
```

---

### Scenario C: ZFS Local Snapshot + Incremental Send to Off-Site TrueNAS / ZFS Host

#### 1. Backup & Replicate Script (`/usr/local/bin/bmdr-backup-zfs.sh`)
Creates an atomic ZFS snapshot tagged with a custom ZFS user property (`org.bmdr:commit`) and replicates incrementally via `zfs send`.

```bash
#!/usr/bin/env bash
set -euo pipefail

DATASET="tank/app-state"
REMOTE_HOST="root@truenas.example.net"
REMOTE_DATASET="backup-pool/app-state"

GIT_SHA=$(git -C /srv/app/repo rev-parse --short HEAD)
SNAP_NAME="bmdr-$(date -u +%Y%m%d-%H%M%S)"

# 1. Consistent database dump before snapshotting
docker exec app-db pg_dump -U appuser -Fc appdb > /srv/app/state/db-dumps/appdb.dump

# 2. Create atomic ZFS snapshot with Git commit metadata property
zfs snapshot -o "org.bmdr:commit=${GIT_SHA}" "${DATASET}@${SNAP_NAME}"

# 3. Find previous common snapshot for incremental send
LAST_SNAP=$(zfs list -H -t snapshot -o name -s creation "$DATASET" | grep '@bmdr-' | tail -n 2 | head -n 1)

if [ -n "$LAST_SNAP" ] && [ "$LAST_SNAP" != "${DATASET}@${SNAP_NAME}" ]; then
  zfs send -I "$LAST_SNAP" "${DATASET}@${SNAP_NAME}" | ssh "$REMOTE_HOST" zfs receive -F "$REMOTE_DATASET"
else
  zfs send "${DATASET}@${SNAP_NAME}" | ssh "$REMOTE_HOST" zfs receive -F "$REMOTE_DATASET"
fi
```

#### 2. Point-in-Time Bare-Metal Restore (`/usr/local/bin/bmdr-restore-zfs.sh`)
Pulls a specific point-in-time snapshot from the remote ZFS server onto a rebuilt bare-metal host and checks out the matching Git commit.

```bash
#!/usr/bin/env bash
set -euo pipefail

SNAP_NAME="${1:?Usage: $0 <snapshot-name-without-dataset>}"
DATASET="tank/app-state"
REMOTE_HOST="root@truenas.example.net"
REMOTE_DATASET="backup-pool/app-state"

# 1. Replicate target point-in-time snapshot back to bare-metal host
ssh "$REMOTE_HOST" zfs send "${REMOTE_DATASET}@${SNAP_NAME}" | zfs receive -F "$DATASET"
zfs rollback -r "${DATASET}@${SNAP_NAME}"

# 2. Read the Git commit property embedded in the ZFS snapshot
GIT_SHA=$(zfs get -H -o value org.bmdr:commit "${DATASET}@${SNAP_NAME}")

git -C /srv/app/repo fetch --all
git -C /srv/app/repo checkout --force "$GIT_SHA"

# 3. Hydrate database and start containers
docker compose -f /srv/app/repo/docker-compose.yml up -d db
until docker exec app-db pg_isready -U appuser; do sleep 2; done
docker exec -i app-db pg_restore -U appuser -d appdb --clean --if-exists < /srv/app/state/db-dumps/appdb.dump

docker compose -f /srv/app/repo/docker-compose.yml up -d --remove-orphans
```
