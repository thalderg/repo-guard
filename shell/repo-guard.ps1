# repo-guard shortcuts for PowerShell (Windows PowerShell 5.1 and PowerShell 7). Loaded from your profile by install.ps1.
# `git clone ...` and `gh repo clone ...` are checked first. Skip once:  $env:RG_SKIP = 1; git clone ...; $env:RG_SKIP = $null
function git {
    if ($args.Count -ge 1 -and $args[0] -eq 'clone' -and -not $env:RG_SKIP) {
        repo-guard clone-check @($args | Select-Object -Skip 1)
        if ($LASTEXITCODE -ne 0) { return }
    }
    & (Get-Command git -CommandType Application | Select-Object -First 1) @args
}
function gh {
    if ($args.Count -ge 2 -and $args[0] -eq 'repo' -and $args[1] -eq 'clone' -and -not $env:RG_SKIP) {
        repo-guard clone-check @($args | Select-Object -Skip 2)
        if ($LASTEXITCODE -ne 0) { return }
    }
    & (Get-Command gh -CommandType Application | Select-Object -First 1) @args
}
function sandbox { repo-guard sandbox @args }
