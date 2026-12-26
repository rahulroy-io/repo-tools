# Run in an interactive PowerShell session: ./activate-pixi.ps1
# Optional: ./activate-pixi.ps1 -Version 0.87.0
# Exit any nested pixi shell before running deactivate-pixi.
# Trust the project directory before running this script. Ignore /tools/ in Git.
# A missing or invalid receipt requires online verification.
#requires -Version 5.1
[CmdletBinding()]
param([ValidatePattern('^v?[0-9]+\.[0-9]+\.[0-9]+$')][string]$Version)

& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    $win = $PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows
    if (!$win -and (!($IsLinux -or $IsMacOS) -or $PSVersionTable.PSVersion.Major -lt 7)) {
        throw 'Use Windows PowerShell 5.1 or PowerShell 7+ on Windows, macOS or Linux.'
    }
    if ($PSVersionTable.PSEdition -eq 'Desktop') {
        $arch = $env:PROCESSOR_ARCHITECTURE
        if ($arch -eq 'AMD64') { $arch = 'X64' }
    } else {
        $arch = [Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture.ToString()
    }
    if ($arch -notin 'X64','Arm64') { throw "Unsupported architecture: $arch" }
    $cpu = if ($arch -eq 'Arm64') { 'aarch64' } else { 'x86_64' }
    $target = if ($win) { 'pc-windows-msvc.exe' } elseif ($IsMacOS) { 'apple-darwin' } else { 'unknown-linux-musl' }
    $asset = "pixi-$cpu-$target"
    $name = if ($win) { 'pixi.exe' } else { 'pixi' }

    $old = Get-Variable -Name __PxSession -Scope Global -ValueOnly -ErrorAction SilentlyContinue
    if (!$old -and (Get-Command deactivate-pixi -ErrorAction SilentlyContinue)) {
        throw 'An unrelated deactivate-pixi command already exists.'
    }
    $tools = Join-Path $PSScriptRoot 'tools/pixi'
    $exe = Join-Path $tools $name
    $receipt = "$exe.sha256"
    $localHome = Join-Path $tools '.pixi-home'
    $cache = Join-Path $tools '.pixi-cache'
    foreach ($dir in $tools,$localHome,$cache) { [void][IO.Directory]::CreateDirectory($dir) }
    $pin = $Version -replace '^v',''
    $before = @{ Path=$env:PATH; PixiHome=$env:PIXI_HOME; Cache=$env:PIXI_CACHE_DIR; Prompt=$function:prompt }
    $base = if ($old) { $old } else { $before }
    $tmp = Join-Path $tools ("px-" + [guid]::NewGuid().ToString('N') + '-' + $name)
    $tls = [Net.ServicePointManager]::SecurityProtocol
    $installed = @()
    $committed = $false
    function Test-PxBinary($file, $expected) {
        try {
            $line = & $file --version 2>$null
            return ($LASTEXITCODE -eq 0 -and "$line" -eq "pixi $expected")
        } catch { return $false }
    }
    try {
        $env:PIXI_HOME = $localHome
        $env:PIXI_CACHE_DIR = $cache
        $valid = $false
        if ([IO.File]::Exists($exe) -and [IO.File]::Exists($receipt)) {
            $parts = [IO.File]::ReadAllText($receipt).Trim() -split ' '
            if ($parts.Count -eq 3 -and $parts[0] -eq $asset -and
                $parts[1] -match '^\d+\.\d+\.\d+$' -and (!$pin -or $pin -eq $parts[1]) -and
                $parts[2] -eq (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash) {
                $resolved = $parts[1]
                $valid = Test-PxBinary $exe $resolved
            }
        }
        if (!$valid) {
            if ($PSVersionTable.PSEdition -eq 'Desktop') {
                [Net.ServicePointManager]::SecurityProtocol = $tls -bor [Net.SecurityProtocolType]::Tls12
            }
            $endpoint = if ($pin) { "tags/v$pin" } else { 'latest' }
            Write-Host "Checking official Pixi release ($endpoint)..."
            $url = "https://api.github.com/repos/prefix-dev/pixi/releases/$endpoint"
            $release = Invoke-RestMethod -Uri $url -TimeoutSec 45 -UseBasicParsing
            $resolved = $release.tag_name -replace '^v',''
            $item = $release.assets | Where-Object { $_.name -eq $asset }
            $download = "https://github.com/prefix-dev/pixi/releases/download/v$resolved/$asset"
            if (@($item).Count -ne 1 -or $resolved -notmatch '^\d+\.\d+\.\d+$' -or ($pin -and $pin -ne $resolved) -or
                $item.browser_download_url -ne $download -or $item.digest -notmatch '^sha256:[a-f0-9]{64}$') {
                throw "No verified standalone asset for $asset. Check the requested release."
            }
            Write-Host "Downloading Pixi $resolved..."
            Invoke-WebRequest -Uri $download -OutFile $tmp -UseBasicParsing -TimeoutSec 600
            $hash = (Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash
            if ("sha256:$hash" -ne $item.digest) { throw 'SHA-256 mismatch. Download rejected.' }
            if (!$win) {
                & /bin/chmod 755 $tmp
                if ($LASTEXITCODE -ne 0) { throw 'Cannot set executable permissions.' }
            }
            if (!(Test-PxBinary $tmp $resolved)) { throw 'Pixi validation failed. Check execution permissions and architecture.' }
            [IO.File]::WriteAllText("$tmp.sha256", "$asset $resolved $hash")
            foreach ($suffix in '', '.sha256') {
                if ([IO.File]::Exists("$exe$suffix")) {
                    [IO.File]::Replace("$tmp$suffix","$exe$suffix","$tmp$suffix.bak")
                } else { [IO.File]::Move("$tmp$suffix","$exe$suffix") }
                $installed += $suffix
            }
        }
        $sep = [IO.Path]::PathSeparator
        if ($tools.Contains([string]$sep)) { throw 'Project path contains the PATH list separator.' }
        $rest = @($base.Path.Split($sep) | Where-Object {
            if ($win) { $_ -ne $tools } else { $_ -cne $tools }
        })
        $env:PATH = (@($tools) + $rest) -join $sep
        $command = Get-Command pixi
        if ((!$win -and $command.Path -cne $exe) -or $command.CommandType -ne 'Application' -or $command.Path -ne $exe) {
            throw 'Another command shadows pixi. Check Get-Command pixi -All.'
        }
        $global:__PxSession = $base
        function global:deactivate-pixi {
            $saved = $global:__PxSession
            $env:PATH = $saved.Path
            $env:PIXI_HOME = $saved.PixiHome
            $env:PIXI_CACHE_DIR = $saved.Cache
            $function:global:prompt = $saved.Prompt
            Remove-Variable __PxSession -Scope Global
            Remove-Item Function:\deactivate-pixi
        }
        function global:prompt {
            Write-Host '(px) ' -ForegroundColor Green -NoNewline
            & $global:__PxSession.Prompt
        }
        $committed = $true
        Write-Host "pixi $resolved"
    } finally {
        if (!$committed) {
            $env:PATH = $before.Path
            $env:PIXI_HOME = $before.PixiHome
            $env:PIXI_CACHE_DIR = $before.Cache
            foreach ($suffix in $installed) {
                if ([IO.File]::Exists("$tmp$suffix.bak")) {
                    [IO.File]::Replace("$tmp$suffix.bak","$exe$suffix","$tmp$suffix")
                } else { [IO.File]::Delete("$exe$suffix") }
            }
        }
        if ($PSVersionTable.PSEdition -eq 'Desktop') { [Net.ServicePointManager]::SecurityProtocol = $tls }
        foreach ($suffix in '', '.sha256', '.bak', '.sha256.bak') {
            Remove-Item -LiteralPath "$tmp$suffix" -Force -ErrorAction SilentlyContinue
        }
    }
}
