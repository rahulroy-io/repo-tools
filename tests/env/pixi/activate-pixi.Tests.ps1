Describe 'Pixi bootstrap' {
    It 'installs, reuses offline and restores after failed activation' {
        $original = $env:PATH
        $scriptFile = Join-Path $TestDrive 'activate-pixi.ps1'
        Copy-Item "$PSScriptRoot/../../../env/pixi/activate-pixi.ps1" $scriptFile
        & $scriptFile -Version v0.87.0
        try {
            (pixi --version) | Should -Be 'pixi 0.87.0'
            $active = $env:PATH
            Mock Invoke-RestMethod { throw 'offline' }
            & $scriptFile
            $env:PATH | Should -BeExactly $active
            { & $scriptFile -Version 0.0.1 } | Should -Throw '*offline*'
            $env:PATH | Should -BeExactly $active
        } finally { deactivate-pixi }
        $env:PATH | Should -BeExactly $original
    }
}
