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

The script prepares the local executable and launches a Pixi shell for the project’s `default` environment, selecting the project beside the script even when invoked from another directory. Pixi controls the prompt. Use `pixi` normally, including to install packages or open another environment; run `exit` to return to the original session. The original `PATH`, `PIXI_HOME`, and `PIXI_CACHE_DIR` are restored even if the shell fails to start.

No dependencies are added automatically. In particular, a `python` command found in the shell is not necessarily Pixi-managed: install Python in the environment if you need it there.

Relative to the script, `tools/pixi/` holds the binary, `.sha256` receipt, `.pixi-home/` (PIXI_HOME) and `.pixi-cache/` (PIXI_CACHE_DIR). Project environments remain under `.pixi/`. A local receipt detects corruption, not malicious replacement of both files. Avoid simultaneous installations.

If verification fails, check GitHub connectivity, API limits, release metadata and execution permissions. Remove conflicting aliases or functions. For a clean reinstall, exit the shell, back up local settings and delete `tools/pixi/`. Remove the copied script to uninstall.
