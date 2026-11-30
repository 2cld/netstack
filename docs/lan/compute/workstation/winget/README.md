[edit](https://github.com/2cld/netstack/edit/master/docs/lan/compute/workstation/winget/README.md) or [../workstation](../) or [../../compute](../../)

# winget package lists

One list per role, installed with `winget import`. Used on the generic VMs in
[vm-baseline](../../vm-baseline.md) so every test VM gets the same software.

| List | Contents | Use |
|------|----------|-----|
| [base.json](./base.json) | Git, 7-Zip, Chrome | Any clean Windows VM |
| [dev-docker.json](./dev-docker.json) | `base` plus Docker Desktop, Node.js LTS, VS Code | Guests that build or run containers |

All package IDs were checked against the
[winget-pkgs](https://github.com/microsoft/winget-pkgs) repository on 2026-11-29. **The lists have not
been installed on a clean VM yet** *(unverified)*. Remove this note after the first run and record the
date, host and Windows build.

## Install

In an administrator PowerShell on the guest, after the `clean-install` snapshot:

```powershell
winget import -i .\dev-docker.json --accept-package-agreements --accept-source-agreements
```

Docker Desktop needs WSL 2 and a restart, and nested virtualization if the guest is a VM. Follow the
steps in the consuming guide (for example the tte Windows setup guide) after the import.

## Rules

- Roles only. No personal apps, logins or remote-access tools. Those stay in the workstation docs
  ([nswin11-cg](../nswin11-cg.md), [ns11fin](../ns11fin/), [catwin](../catwin/)).
- Do not refactor the workstation docs to use these lists until one list has installed a clean VM
  successfully ([#49](https://github.com/2cld/netstack/issues/49)).
- Add a package by ID with `winget search <name>` then `winget show <id>`. Add it to the JSON file and
  keep the entries sorted by role (base entries first).
- To capture a working machine as a starting point: `winget export -o mylist.json`. Then trim it to
  the role.
