# Removes everything install.ps1 added (Windows). Your reports and quarantine in ~\.repo-guard are kept.
# Run:  powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
$Tag = '# repo-guard'
$Bin = Join-Path $HOME 'bin'
# (-Unix: for ~/.bashrc, written without a byte-order mark and with LF line ends, or bash fails on it)
function Remove-Tagged($file, [switch]$Unix) {
    if (Test-Path $file) {
        $keep = @(Get-Content $file | Where-Object { -not $_.TrimEnd().EndsWith($Tag) })
        if ($Unix) { [IO.File]::WriteAllText($file, (($keep -join "`n") + "`n")) }
        else { Set-Content -Path $file -Value $keep -Encoding UTF8 }
    }
}
Unregister-ScheduledTask -TaskName 'repo-guard weekly scan' -Confirm:$false -ErrorAction SilentlyContinue
$Docs = [Environment]::GetFolderPath('MyDocuments')
Remove-Tagged (Join-Path $Docs 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1')
Remove-Tagged (Join-Path $Docs 'PowerShell\Microsoft.PowerShell_profile.ps1')
Remove-Tagged (Join-Path $HOME '.bashrc') -Unix
Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $Bin 'repo-guard.cmd'), (Join-Path $Bin 'repo-guard')
if (Get-Command docker -ErrorAction SilentlyContinue) { docker image rm repo-guard-scan repo-guard-sandbox *> $null }
Write-Host 'repo-guard removed. Kept: ~\.repo-guard (reports, quarantine), and ~\bin on your user PATH.'
Write-Host 'Force-push rules on GitHub stay until: repo-guard protect-repos --disable-all (run it before uninstalling).'
