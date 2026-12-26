# Project-local Pixi

Copy one script beside `pixi.toml`. Run interactively from a trusted checkout. Ignore `/tools/` and `/.pixi/` in Git.

PowerShell (Windows 5.1 or PowerShell 7+ on Windows, Linux or macOS):

```powershell
./activate-pixi.ps1 # or ./activate-pixi.ps1 -Version 0.87.0
```

Bash or Zsh (Linux or macOS; standard Unix utilities, curl, jq and sha256sum or shasum):

```sh
source ./activate-pixi.sh # or source ./activate-pixi.sh --version 0.87.0
```

Targets x64 and ARM64 where official standalone binaries with SHA-256 metadata exist. A leading `v` is optional. First use downloads the latest stable release from GitHub unless pinned. Valid installations are reused offline, not automatically upgraded. Pin another version to change it.

The green `(px)` prefix means the CLI is on PATH. Run `pixi install`, then `pixi shell`. Exit that shell before running `deactivate-pixi` to restore the original session.

Relative to the script, `tools/pixi/` holds the binary, `.sha256` receipt, `.pixi-home/` (PIXI_HOME) and `.pixi-cache/` (PIXI_CACHE_DIR). Project environments remain under `.pixi/`. A local receipt detects corruption, not malicious replacement of both files. Avoid simultaneous installations.

If verification fails, check GitHub connectivity, API limits, release metadata and execution permissions. Remove conflicting aliases or functions. For a clean reinstall, deactivate, back up local settings and delete `tools/pixi/`. Remove the copied script to uninstall.
