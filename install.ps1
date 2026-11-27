# Installs repo-guard for this user on Windows 10/11. Every step is undone by uninstall.ps1. No administrator rights needed.
# Run from the repo-guard folder:   powershell -ExecutionPolicy Bypass -File .\install.ps1
# Needs: Python 3, Git for Windows, Docker Desktop (WSL 2), and for GitHub checks the GitHub CLI (gh), logged in.
$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$Tag = '# repo-guard'
$Bin = Join-Path $HOME 'bin'

function Find-Python {
    foreach ($c in 'python', 'py', 'python3') {
        $cmd = Get-Command $c -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $cmd) { continue }
        try {
            $p = & $cmd.Source -c "import sys; print(sys.executable if sys.version_info >= (3, 9) else '')" 2>$null
            if ($LASTEXITCODE -eq 0 -and $p) { return $p.Trim() }
        } catch { }
    }
    return $null
}
# removes our tagged lines from a text file, keeps everything else
# (-Unix: for ~/.bashrc, written without a byte-order mark and with LF line ends, or bash fails on it)
function Remove-Tagged($file, [switch]$Unix) {
    if (Test-Path $file) {
        $keep = @(Get-Content $file | Where-Object { -not $_.TrimEnd().EndsWith($Tag) })
        if ($Unix) { [IO.File]::WriteAllText($file, (($keep -join "`n") + "`n")) }
        else { Set-Content -Path $file -Value $keep -Encoding UTF8 }
    }
}

$Py = Find-Python
if (-not $Py) { throw 'Python 3.9+ is needed: winget install Python.Python.3.12  (or https://www.python.org/downloads/windows/ and tick "Add python.exe to PATH"). Then open a new PowerShell and run this again.' }
if (-not (Get-Command git -CommandType Application -ErrorAction SilentlyContinue)) { throw 'Git is needed: winget install Git.Git  (then open a new PowerShell and run this again).' }

Write-Host '1/5 command on the PATH (~\bin\repo-guard.cmd, and ~/bin/repo-guard for Git Bash)'
New-Item -ItemType Directory -Force -Path $Bin, (Join-Path $HOME '.repo-guard') | Out-Null
# -X utf8: reports and messages use UTF-8 whatever the Windows code page is
Set-Content -Path (Join-Path $Bin 'repo-guard.cmd') -Encoding ASCII -Value "@`"$Py`" -X utf8 `"$Root\bin\repo-guard`" %*"
$PyPosix = $Py -replace '\\', '/'; $RootPosix = $Root -replace '\\', '/'
[IO.File]::WriteAllText((Join-Path $Bin 'repo-guard'), "#!/bin/sh`nexec `"$PyPosix`" -X utf8 `"$RootPosix/bin/repo-guard`" `"`$@`"`n")
$UserPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if (-not (($UserPath -split ';') -contains $Bin)) {
    [Environment]::SetEnvironmentVariable('Path', ($(if ($UserPath) { "$UserPath;$Bin" } else { $Bin })), 'User')
    Write-Host "   added $Bin to your user PATH"
}
$env:Path = "$env:Path;$Bin"

Write-Host '2/5 container images'
$dockerOk = $false
if (Get-Command docker -ErrorAction SilentlyContinue) { try { docker info *> $null; $dockerOk = ($LASTEXITCODE -eq 0) } catch { $dockerOk = $false } }
if ($dockerOk) {
    docker build -q -t repo-guard-scan -f "$Root\docker\scan.Dockerfile" "$Root\docker" | Out-Null
    docker build -q -t repo-guard-sandbox -f "$Root\docker\sandbox.Dockerfile" "$Root\docker" | Out-Null
} else {
    Write-Host '   Docker is not reachable now. The images are built at first use. Until Docker runs, scans stop with "NOT CHECKED".'
    Write-Host '   Install/start Docker Desktop: winget install Docker.DockerDesktop  (WSL 2 backend), then start it from the Start menu.'
}

Write-Host '3/5 git / gh clone shortcuts (PowerShell profiles, and Git Bash if installed)'
$Docs = [Environment]::GetFolderPath('MyDocuments')
$Line = ". `"$Root\shell\repo-guard.ps1`"  $Tag"
foreach ($prof in (Join-Path $Docs 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1'), (Join-Path $Docs 'PowerShell\Microsoft.PowerShell_profile.ps1')) {
    New-Item -ItemType Directory -Force -Path (Split-Path $prof) | Out-Null
    Remove-Tagged $prof
    Add-Content -Path $prof -Value $Line -Encoding UTF8
    Write-Host "   $prof"
}
$GitBash = Join-Path $env:ProgramFiles 'Git\bin\bash.exe'
if (Test-Path $GitBash) {
    $rc = Join-Path $HOME '.bashrc'
    Remove-Tagged $rc -Unix
    [IO.File]::AppendAllText($rc, "export REPO_GUARD_ROOT=`"$RootPosix`"; [ -f `"$RootPosix/shell/repo-guard.sh`" ] && . `"$RootPosix/shell/repo-guard.sh`"  $Tag`n")
    Write-Host "   $rc (Git Bash)"
}
if ((Get-ExecutionPolicy) -in 'Restricted', 'AllSigned') {
    Write-Host '   NOTE: PowerShell blocks profile scripts on this computer, so the git/gh shortcuts will not load.'
    Write-Host '   To allow your own local scripts (your decision):  Set-ExecutionPolicy -Scope CurrentUser RemoteSigned'
}

Write-Host '4/5 weekly machine scan (Task Scheduler, Sundays 10:00)'
$action = New-ScheduledTaskAction -Execute (Join-Path $Bin 'repo-guard.cmd') -Argument 'machine-scan --quarantine --weekly'
$trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 10:00
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 2)
Register-ScheduledTask -TaskName 'repo-guard weekly scan' -Action $action -Trigger $trigger -Settings $settings `
    -Description 'repo-guard: PolinRider leftovers, known-bad lists, force-push protection' -Force | Out-Null
Write-Host '   task "repo-guard weekly scan" (check: Task Scheduler, or Get-ScheduledTask "repo-guard weekly scan")'

Write-Host '5/5 known-bad lists'
& (Join-Path $Bin 'repo-guard.cmd') update-lists
if ($LASTEXITCODE -ne 0) { Write-Host '   Could not download the lists now (no internet?). The weekly job retries.' }

Write-Host ''
Write-Host 'Done. Open a new PowerShell (or Git Bash) window.'
Write-Host 'Optional: OSV-Scanner for wider package checks: https://google.github.io/osv-scanner/installation/'
Write-Host 'Force-push protection (you switch it): repo-guard protect-repos   (status) | --apply (ON) | --disable-all (OFF)'
