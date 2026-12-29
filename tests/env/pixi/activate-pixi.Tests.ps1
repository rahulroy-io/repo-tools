Describe 'Pixi bootstrap' {
    It 'opens the default shell from outside the project and restores variables on exit and failure' {
        $project = Join-Path $TestDrive 'project with spaces'
        $outside = Join-Path $TestDrive 'outside'
        New-Item -ItemType Directory -Force $project, $outside | Out-Null
        $scriptFile = Join-Path $project 'activate-pixi.ps1'
        Copy-Item "$PSScriptRoot/../../../env/pixi/activate-pixi.ps1" $scriptFile
        $platform = if ($IsLinux) { if ([System.Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture -eq 'Arm64') { 'linux-aarch64' } else { 'linux-64' } } elseif ($IsMacOS) { if ([System.Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture -eq 'Arm64') { 'osx-arm64' } else { 'osx-64' } } else { 'win-64' }
        @"
[workspace]
name = "shell-test"
version = "0.1.0"
channels = []
platforms = ["$platform"]
"@ | Set-Content (Join-Path $project 'pixi.toml')
        $sourceTools = "$PSScriptRoot/../../../env/pixi/tools/pixi"
        if (Test-Path (Join-Path $sourceTools 'pixi.exe.sha256')) {
            New-Item -ItemType Directory -Force (Join-Path $project 'tools/pixi') | Out-Null
            Copy-Item (Join-Path $sourceTools 'pixi.exe*') (Join-Path $project 'tools/pixi')
        }
        $runner = Join-Path $TestDrive 'runner.ps1'
        $escapedScript = $scriptFile.Replace("'", "''")
        $escapedOutside = $outside.Replace("'", "''")
        @"
`$ErrorActionPreference = 'Stop'
Set-Location '$escapedOutside'
`$env:PIXI_HOME = 'original-home'
`$env:PIXI_CACHE_DIR = 'original-cache'
`$env:PIXI_OFFLINE = 'true'
`$original = `$env:PATH
& '$escapedScript' -Version 0.87.0
if (`$env:PATH -cne `$original -or `$env:PIXI_HOME -cne 'original-home' -or `$env:PIXI_CACHE_DIR -cne 'original-cache') { throw 'Variables not restored' }
Write-Output 'RESTORED'
Remove-Item '$($project.Replace("'", "''"))/pixi.toml'
try { & '$escapedScript'; throw 'Expected failure' } catch { if (`$_.Exception.Message -eq 'Expected failure') { throw } }
if (`$env:PATH -cne `$original -or `$env:PIXI_HOME -cne 'original-home' -or `$env:PIXI_CACHE_DIR -cne 'original-cache') { throw 'Failure did not restore variables' }
Write-Output 'FAILURE-RESTORED'
Remove-Item Env:PIXI_HOME, Env:PIXI_CACHE_DIR
try { & '$escapedScript'; throw 'Expected failure' } catch { if (`$_.Exception.Message -eq 'Expected failure') { throw } }
if ((Test-Path Env:PIXI_HOME) -or (Test-Path Env:PIXI_CACHE_DIR) -or `$env:PATH -cne `$original) { throw 'Unset variables not restored' }
Write-Output 'UNSET-RESTORED'
"@ | Set-Content $runner
        $shell = (Get-Process -Id $PID).Path
        $output = @('Write-Output "INSIDE:$env:PIXI_ENVIRONMENT_NAME"', 'Write-Output "PROJECT:$env:PIXI_PROJECT_ROOT"', 'Write-Output "COMMAND:$((Get-Command pixi).Source)"', 'Write-Output "HOME:$env:PIXI_HOME"', 'Write-Output "CACHE:$env:PIXI_CACHE_DIR"', 'exit') | & $shell -NoProfile -File $runner 2>&1 | Out-String
        $LASTEXITCODE | Should Be 0
        $output | Should Match 'INSIDE:default'
        $output | Should Match ([regex]::Escape("PROJECT:$project"))
        $binaryName = if ($IsWindows -or $PSVersionTable.PSEdition -eq 'Desktop') { 'pixi.exe' } else { 'pixi' }
        $output | Should Match ([regex]::Escape("COMMAND:$(Join-Path $project "tools/pixi/$binaryName")"))
        $output | Should Match ([regex]::Escape("HOME:$(Join-Path $project 'tools/pixi/.pixi-home')"))
        $output | Should Match ([regex]::Escape("CACHE:$(Join-Path $project 'tools/pixi/.pixi-cache')"))
        $output | Should Match 'RESTORED'
        $output | Should Match 'FAILURE-RESTORED'
        $output | Should Match 'UNSET-RESTORED'
    }
}
