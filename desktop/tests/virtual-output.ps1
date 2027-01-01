# One-off test on GitHub-hosted Windows images only. No system setting
# changes on developer machines, no redistribution in artifacts.
$ErrorActionPreference='Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') { throw 'Hosted runner required' }
$target = Join-Path $env:RUNNER_TEMP 'reverb-output'
$null = New-Item -ItemType Directory $target
$archive = "$target\vb.zip"
Invoke-WebRequest 'https://download.vb-audio.com/Download_CABLE/VBCABLE_Driver_Pack46.zip' -OutFile $archive
if ((Get-FileHash $archive).Hash -ne 'BC44E8974191A5A2427D6C979E2DAB08DBB09925F3F435DFA2F0BA3E45B6EB90') {
    throw 'Unexpected driver package'
}
Expand-Archive $archive -DestinationPath $target
$signature = Get-AuthenticodeSignature "$target\vbaudio_cable64_win10.cat"
if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notlike '*Microsoft Windows Hardware Compatibility Publisher*') {
    throw 'Unverified driver catalog'
}
& "$env:RUNNER_TEMP\setup-test-audio.exe" "$target\vbMmeCable64_win10.inf"
if ($LASTEXITCODE) { throw "Setup failed: $LASTEXITCODE" }
for ($i=0; $i -lt 25; $i++) {
    $output = Get-PnpDevice -PresentOnly -Class AudioEndpoint -ErrorAction SilentlyContinue |
        Where-Object { $_.Status -eq 'OK' -and $_.FriendlyName -like '*VB-Audio*' }
    if ($output) { break }
    Start-Sleep -Seconds 1
}
if (!$output) { throw 'Virtual device not ready' }
$output | Format-Table -Property Status,FriendlyName
Start-Sleep -Seconds 3
& "$PSScriptRoot\windows-lab.ps1" -Archive (Get-Item "$PSScriptRoot\..\dist\Reverb-Windows-*.zip").FullName -Meter "$env:RUNNER_TEMP\setup-test-audio.exe"
$env:REVERB_METER = "$env:RUNNER_TEMP\setup-test-audio.exe"
python3 "$PSScriptRoot\smoke.py" --windows-render
if ($LASTEXITCODE) { throw 'MediaPlayer HTTP test failed' }
