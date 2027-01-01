# Only open the bundled spoken introduction on the isolated QA machine.
param(
    [Parameter(Mandatory)][string]$Archive,
    [Parameter(Mandatory)][string]$Meter
)
$ErrorActionPreference = "Stop"
if (Get-Process -Name Reverb -ErrorAction SilentlyContinue) { throw "Close the existing Reverb window first." }
$root = Join-Path ([IO.Path]::GetTempPath()) ("reverb-lab-" + [guid]::NewGuid())
$null = New-Item -Type Directory -Path $root
try {
    $meterFile = (Resolve-Path -LiteralPath $Meter).Path
    Expand-Archive -LiteralPath $Archive -DestinationPath $root
    $app = Join-Path $root 'Reverb'
    $profileRoot = Join-Path $root 'profile'
    $homeDir = Join-Path $profileRoot 'Reverb\Desktop'
    $null = New-Item -Type Directory -Path $homeDir -Force
    $utf = [System.Text.UTF8Encoding]::new($false)
    [IO.File]::WriteAllText("$homeDir\library-v1.json",'{"consent":1,"feeds":[],"history":[],"prefs":{"autoCheck":false}}',$utf)
    [IO.File]::AppendAllText("$app\ui\model.cjs",[Environment]::NewLine + [IO.File]::ReadAllText("$PSScriptRoot\clock.js") + [Environment]::NewLine + [IO.File]::ReadAllText("$PSScriptRoot\windows-lab.js"),$utf)
    $info = [Diagnostics.ProcessStartInfo]::new("$app\Reverb.exe")
    $info.WorkingDirectory = $app
    $info.UseShellExecute = $false
    $info.EnvironmentVariables.Remove('REVERB_TEST_VIEW')
    $info.EnvironmentVariables['REVERB_TEST_PROFILE'] = $profileRoot
    $info.EnvironmentVariables['REVERB_METER'] = $meterFile
    $p = [Diagnostics.Process]::Start($info)
    try {
        if (!$p.WaitForExit(75000)) { throw "Audio timeout" }
        $report = @(Get-Content -LiteralPath "$profileRoot\checks.txt")
        $report | Where-Object { $_ -match '^(endpoint peaks|media positions|audio )' }
        if ($p.ExitCode -ne 0 -or $report[-1] -ne 'audio passed') { throw "Failed audio" }
        if (@(Get-ChildItem $homeDir -Filter '*.protected').Count) { throw "Unexpected saved sessions" }
    } finally {
        if (!$p.HasExited) { $p.Kill(); $p.WaitForExit() }
        $p.Dispose()
    }
} finally {
    Start-Sleep -Milliseconds 800
    Remove-Item -LiteralPath $root -Recurse -Force
    Write-Host 'Temporary profile removed'
}
