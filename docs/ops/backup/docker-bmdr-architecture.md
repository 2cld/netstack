# Point-in-Time Aware Bare Metal Disaster Recovery (BMDR) for Docker

To build a **point-in-time aware Bare Metal Disaster Recovery (BMDR)** setup for a containerized website, separate your stack into three strictly decoupled layers: **ephemeral compute**, **declarative configuration**, and **versioned data state**.

Because the website runs in Docker, your bare-metal host only needs a minimal OS, a container runtime, and an automation agent to rebuild the entire stack identically from scratch.

---

## 1. The 3-Layer Architecture

| Layer | Role in BMDR | Ephemeral vs. Persistent | How It Is Restored |
| :--- | :--- | :--- | :--- |
| **1. Bare Metal & Runtime** | Base Linux OS, Docker Engine, network/VPN tunnels, and backup client. | **Ephemeral** (disposable host) | Rebuilt via automated OS installer (`cloud-init`/PXE) + Ansible/bash bootstrap script. |
| **2. Service Definition** | `docker-compose.yml`, reverse proxy configs, `.env` templates, and systemd timers. | **Declarative / Versioned** | Pulled from a specific Git commit or tag matching the recovery timestamp. |
| **3. Data State** | Databases, uploaded media, and persistent volumes. | **Persistent & Immutable** | Restored to a specific point-in-time snapshot before starting containers. |

---

## 2. Organizing Data for Point-in-Time Awareness

To ensure your automation can restore both the **service version** and the **exact matching data state**, avoid backing up live Docker named volumes directly (which risks database corruption) and instead enforce a structured directory layout on the host:

```text
/srv/app/
├── repo/                  # Git checkout (docker-compose.yml, proxy configs)
├── state/                 # Persistent application data (bind-mounted into containers)
│   ├── uploads/           # Static user uploads/media
│   └── db-dumps/          # Consistent point-in-time database dumps (e.g., pg_dump, mysqldump)
└── secrets/               # Encrypted env files (decrypted at runtime via SOPS/age or vault)
```

### Achieving Point-in-Time Consistency

* **Database Dumps vs. Raw Files:** Never rely solely on copying live database files (`postgres/data` or `mysql/`) while a container is running. Run a pre-backup hook that executes a consistent dump (`pg_dump` / `mariabackup`) or uses copy-on-write filesystem snapshots (ZFS/Btrfs) into `/srv/app/state/db-dumps/`.
* **Tagging Snapshots with Git Commits:** When your backup tool (e.g., `restic` or `borg`) creates a snapshot, tag it with the active Git commit hash of your `docker-compose.yml` repo:

```bash
GIT_SHA=$(git -C /srv/app/repo rev-parse --short HEAD)
restic backup /srv/app/state --tag "commit:${GIT_SHA}"
```

This guarantees your DR script can query a specific timestamp, pull the exact `commit:<SHA>` tag from the backup metadata, check out that identical infrastructure code in Git, and restore the matching data.

---

## 3. The Idempotent BMDR Rebuild Workflow

When testing a bare-metal recovery on a blank machine (or wiped VM), your automation script should execute these steps idempotently—meaning if it fails halfway through and you re-run it, it converges cleanly without duplicating data or breaking permissions:

1. **Bootstrap Base Dependencies:** Install Docker, Docker Compose, Git, and your backup client (`restic`/`borg`) via package manager.
2. **Pull Infrastructure Definition:** Clone or reset `/srv/app/repo` to the target Git commit (or latest).
3. **Restore Point-in-Time State:**
   * Wipe any partial `/srv/app/state` directory on the fresh target.
   * Restore the chosen snapshot timestamp from your off-site backup repository into `/srv/app/state`.
4. **Hydrate Database Before App Boot:**
   * Start *only* the database container first (`docker compose up -d db`).
   * Wait for the healthcheck to pass, then idempotently import the restored dump file from `/srv/app/state/db-dumps/`.
5. **Bring Up Application & Ingress:**
   * Run `docker compose up -d --remove-orphans` to launch the web container and reverse proxy/tunnel.
   * Run an automated HTTP smoke test against the local endpoint to verify Recovery Time Objective (RTO) completion.

---

## 4. Practical Tips for Running Your BMDR Test

* **Use Bind Mounts Over Named Volumes:** Explicit host paths (`/srv/app/state/uploads:/app/uploads`) make it transparent what is stateful versus ephemeral and prevent Docker from generating random volume hashes during rebuilds.
* **Test on a Blank VM First:** Before wiping physical hardware, validate your RTO runbook against a clean Ubuntu/Debian VM with identical disk partitioning to verify your bootstrap script needs zero manual prompts.
* **Isolate Egress During Tests:** When running a DR drill while production is still live, block outbound webhooks, email notifications, or DNS updates in your test environment so the restored site doesn't conflict with production.
