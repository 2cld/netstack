# Site install survey (human step-by-step checklist)

**What it is:** the checklist a site's operator (`wip/<site-ops>`) works through to register a site: its devices, storage, services, media, backups and recovery. The coordinator (`wip/<cat9-ops>`, for example `wip/chris`) asks, records and does the repo work. **First run:** sl, 2026-11-26 to 2026-11-28 ([sl#39](https://github.com/2cld/sl/issues/39)). Every lesson from that run is built into the steps below.

**How to use it:** copy the checklist into an issue on the site's repo. The operator ticks each step and pastes evidence. Steps marked **(coordinator)** are repo work. Gaps found are filed as separate issues, not fixed inside the survey issue.

**Tools:** [storage-index tools](../storage-index/tools/README.md) (index, breadcrumbs, collector). Network and compute sections are stubs until [netstack#66](https://github.com/2cld/netstack/issues/66).

**Time on sl:** about 2.5 hours of operator time over three days, most of it waiting for scans (a 1.1 TB data drive about 15 minutes, a drive with 427,000 files about 20) and fixing the tools on the way. The coordinator side took longer than the operator side.

---

## A. Before you start (coordinator)
- [ ] **A1** Write a device manifest for every drive you already know about in `ops/storage/devices/<serial>.md`. **The file name is the disk serial**: the tag the tool writes on each drive points at that path. Fields: `device_id`, `serial`, `label`, `kind` (`disk` or `pool`), `state` (`attached`, `offline`, `visiting`, `in-transit`, `retired`). Drives owned by another site get a **visit record** (`state: visiting`, `owner_site`, `owner_manifest` as a full link, `arrived`, `purpose`, `expected_departure`), never a copy of the owner's record.
- [ ] **A2** Post the last known health and index facts for comparison.

## B. Prepare the machine (operator)
- [ ] **B1** Open PowerShell **as Administrator**: right-click, "Run as administrator". Check the title bar says `Administrator`.
- [ ] **B2** Check it is 64-bit PowerShell. A 32-bit window reads a different part of the registry and some answers come back empty. Expect `True`:
```ps
[Environment]::Is64BitProcess
```
- [ ] **B3** Download the tools from `master`:
```ps
mkdir C:\storage-index -Force; cd C:\storage-index
$b = 'https://raw.githubusercontent.com/2cld/netstack/master/docs/ops/storage-index/tools'
foreach ($f in 'storage-index.ps1','test-storage-index.ps1','site-storage-collect.ps1','test-site-storage-collect.ps1','storage-index.sh','site-storage-collect.sh') { iwr "$b/$f" -OutFile $f }
```
- [ ] **B4** Check the version you got (paste the line):
```ps
Select-String -Path .\storage-index.ps1 -Pattern "Version = '" | Select-Object -First 1
```
- [ ] **B5** Run both tests. Each must end `failed 0`. Paste the last line of each:
```ps
powershell -ExecutionPolicy Bypass -File .\test-storage-index.ps1
powershell -ExecutionPolicy Bypass -File .\test-site-storage-collect.ps1
```

## C. Survey the devices (operator)
- [ ] **C1** List the disks and volumes. Paste the output:
```ps
Get-Disk | Format-Table Number,FriendlyName,SerialNumber,@{n='GB';e={[math]::Round($_.Size/1GB)}},BusType,PartitionStyle
```
- [ ] **C2** Check each serial against the sticker on the drive. Say "ok" or list mismatches.
- [ ] **C3** List the storage at the site that is **not** attached, one line each: what it is, where it sits, who owns it. Visiting drives owned by another site are recorded at the owner, not here.
- [ ] **C4** Network facts. Paste `ipconfig`, then one line each: router, ISP, power (generator, UPS), anything else on the LAN (tuners, NAS). The coordinator compares this with `site-config.yml`; a LAN address on DHCP is recorded as "last seen", and the federation uses the ZeroTier address.

## D. Index every attached drive (operator)
Same Administrator window. Output goes to `C:\storage-index\out`. A large drive takes 15 to 20 minutes.
- [ ] **D1** Scan one drive read-only (change the letter). Paste the `done:` and `WARNING` lines:
```ps
powershell -ExecutionPolicy Bypass -File .\storage-index.ps1 -Root F:\ -Site <site> -Out C:\storage-index\out
```
Read the `done:` line: `skipped` is split into access, system, links, depth. `system` (System Volume Information, recycle bins) is normal. `WARNING INCOMPLETE` means some folders were not read; if you are already Administrator, those belong to other accounts and can be accepted.
- [ ] **D2** Repeat D1 for each attached drive. For the OS drive use `-Level L0` (top level only).
- [ ] **D3** Write the breadcrumbs, one drive at a time: the same command with `-WriteBreadcrumb`. Read the preview (serial and text), type `YES` only if right, and paste the `== written` line. If the tool stops with exit 5 ("cannot write"), the window is not Administrator. For a **visiting** drive add `-ManifestUrl <owner manifest link>` so its tag points at its owner.

## E. Hand over (operator says "done", coordinator does the rest)
- [ ] **E1 (operator)** Comment "index done".
- [ ] **E2 (coordinator)** Fetch `C:\storage-index\out` over SSH, commit it to the private index repo, compare with A2, and update the manifests.
- [ ] **E3 (coordinator)** Optional cross-check: the bash tool in WSL on one drive, then compare with the PowerShell result. In WSL a Windows drive must be mounted first (`sudo mkdir -p /mnt/d && sudo mount -t drvfs D: /mnt/d`); the tool refuses an unmounted folder.

## F. Storage map and visit list (operator, one command)
- [ ] **F1** In **WSL**, run the collector. It reads the manifests from the site repo and the scans from `C:\` directly, and prints the map and the visit list:
```bash
cd ~/<site> && git pull && /mnt/c/storage-index/site-storage-collect.sh --site <site> --manifests ~/<site>/ops/storage/devices --index /mnt/c/storage-index/out --out ~/collected --health /mnt/c/ProgramData/<site>-ops/disk-health.txt && cat ~/collected/storage-map.md ~/collected/visit-list.md
```
Paste the output. The coordinator does any PowerShell cross-check.

## G. Services, media, backup and recovery (operator answers)
One command each; paste the output.
- [ ] **G1** Scheduled tasks a rebuild must recreate (say what each unfamiliar one is):
```ps
Get-ScheduledTask | Where-Object { $_.TaskPath -eq '\' } | Format-Table TaskName,State -AutoSize
```
- [ ] **G2** Services that must start on their own (adjust the names to the site):
```ps
Get-Service ZeroTierOneService,sshd | Format-Table Name,Status,StartType -AutoSize
```
- [ ] **G3** Auto sign-in, if an add-on needs a logged-in session (expect `1`):
```ps
(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon').AutoAdminLogon
```
- [ ] **G4** Media service libraries (Plex shown; the token is read locally and not printed). Compare with the library map:
```ps
$t=(Get-ItemProperty 'HKCU:\Software\Plex, Inc.\Plex Media Server').PlexOnlineToken; ([xml](Invoke-WebRequest -UseBasicParsing "http://127.0.0.1:32400/library/sections?X-Plex-Token=$t").Content).MediaContainer.Directory | ForEach-Object { "{0,-22} {1,-7} {2}" -f $_.title,$_.type,(($_.Location | ForEach-Object { $_.path }) -join '; ') }
```
- [ ] **G5** What arrives from other sites (newest files in the backup receiver folder):
```ps
Get-ChildItem <receiver folder> -Recurse -File | Sort-Object LastWriteTime -Descending | Select-Object -First 6 | Format-Table LastWriteTime,Length,FullName -AutoSize
```
- [ ] **G6** Who is connected to the site's shares right now:
```ps
Get-SmbSession | Format-Table ClientComputerName,ClientUserName,NumOpens -AutoSize
```
- [ ] **G7** Plain answers, one line each ("don't know" is fine): (a) what this site sends to other sites, and how; (b) media flows you know of between sites; (c) which drives travel, between which sites, how often; (d) who else could run this site, and where that is written.
- [ ] **G8** Recovery: for each scenario in the site's DR test plan, mark done (date), not run, or not applicable. The coordinator proposes marks from the evidence first.

## Network and compute (stubs, netstack#66)
- [ ] **N1** Network devices: router, switches, tuners, NAS, with MAC or serial. (Index and checks not built yet.)
- [ ] **K1** Hosts: service tag or board serial, OS build, CPU and RAM, virtual switches and VMs. (Index and checks not built yet.)

## H. Close out (coordinator)
- [ ] **H1** Update the federation backup matrix from G and file each gap as an issue on the owning repo.
- [ ] **H2** Record timings and every unclear step; fix this template.

---

## Lessons from the first run (sl, 2026-11-28)
| What went wrong | Fixed by |
|---|---|
| Breadcrumb write failed with "access denied" after typing YES | B1 Administrator step; the tool now checks before asking (exit 5) |
| A depth cap of 12 silently missed 2,052 folders and 46 GiB | depth 64; skips counted by reason; `WARNING INCOMPLETE` |
| Every drive flagged INCOMPLETE because of System Volume Information | counted as `system`, not incomplete |
| A test broke folder listing in an interactive session but not over SSH | test fixed; tests are run in the operator's own session before release |
| The bash L0 "oldest" date was the last file's date | fixed; found only because the two tools were compared |
| WSL indexed an unmounted `/mnt/d` as a 1 TB empty disk | the tool refuses and prints the mount command |
| Manifest file names did not match the links in the tags | A1 rule: file name = serial |
| `dir` typed for `diff` in the cross-check | comparisons moved to the coordinator (E3) |
| The collector step sent the operator between WSL, PowerShell and C: | F1 is one WSL command that prints the result |
| A 32-bit PowerShell window returned an empty registry value | B2 check |
| "Paste the output" where the result is in files | every step says what to paste |

Related: [netstack#57](https://github.com/2cld/netstack/issues/57) (storage index), [netstack#66](https://github.com/2cld/netstack/issues/66) (network and compute), [netstack#54](https://github.com/2cld/netstack/issues/54) (notifications), [media-storage-process](../storage-index/media-storage-process.md), [windows-host-boot-recovery-pattern](./windows-host-boot-recovery-pattern.md), [bmr-pattern](./bmr-pattern.md).
