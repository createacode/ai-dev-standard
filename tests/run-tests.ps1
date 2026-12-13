#requires -Version 5.1
<#
.SYNOPSIS
    Tests for the template build and validation scripts.

.DESCRIPTION
    Runs the repository checks, then repeats destructive checks inside a
    temporary copy of the repository. The working tree is never modified.
    This file is ASCII-only on purpose: Windows PowerShell 5.1 reads BOM-less
    scripts with the ANSI code page.

.PARAMETER KeepTemp
    Keep the temporary sandbox directories for debugging.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests/run-tests.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tests/run-tests.ps1 -KeepTemp
#>
[CmdletBinding()]
param(
    [switch]$KeepTemp
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)

$script:passed = 0
$script:failed = 0

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Message
    )
    if (-not $Condition) {
        throw $Message
    }
}

function New-Sandbox {
    $dir = Join-Path $env:TEMP ("develop-tests-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $dir | Out-Null

    Get-ChildItem -LiteralPath $repoRoot -Force |
        Where-Object { $_.Name -ne '.git' } |
        ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination $dir -Recurse -Force
        }

    return $dir
}

function Remove-Sandbox {
    param([string]$Path)
    if ($KeepTemp) {
        Write-Host "       kept sandbox: $Path"
        return
    }
    if (Test-Path -LiteralPath $Path) {
        Remove-Item -LiteralPath $Path -Recurse -Force
    }
}

function Invoke-RepoScript {
    param(
        [string]$Root,
        [string]$Relative,
        [string[]]$ScriptArgs = @()
    )

    $path = Join-Path $Root $Relative
    $output = & powershell -NoProfile -ExecutionPolicy Bypass -File $path @ScriptArgs 2>&1
    $code = $LASTEXITCODE

    return [pscustomobject]@{
        ExitCode = $code
        Output   = (($output | Out-String).Trim())
    }
}

function Test-Case {
    param(
        [string]$Name,
        [scriptblock]$Body
    )

    try {
        & $Body
        Write-Host "[PASS] $Name"
        $script:passed++
    }
    catch {
        Write-Host "[FAIL] $Name"
        Write-Host "       $($_.Exception.Message)"
        $script:failed++
    }
}

# ---------------------------------------------------------------------------
# Positive checks against the real working tree
# ---------------------------------------------------------------------------
Test-Case 'generated templates are in sync' {
    $result = Invoke-RepoScript -Root $repoRoot -Relative 'scripts/build-templates.ps1' -ScriptArgs @('-Check')
    Assert-True ($result.ExitCode -eq 0) "expected exit 0, got $($result.ExitCode): $($result.Output)"
    Assert-True ($result.Output -match 'in sync') 'output does not report sync'
}

Test-Case 'repository checks pass' {
    $result = Invoke-RepoScript -Root $repoRoot -Relative 'scripts/check-templates.ps1'
    Assert-True ($result.ExitCode -eq 0) "expected exit 0, got $($result.ExitCode): $($result.Output)"
}

Test-Case 'docs and tests layout exists' {
    $readmePath = Join-Path $repoRoot 'docs/readme.md'
    $developPath = Join-Path $repoRoot 'docs/develop-readme.md'
    $testPath = Join-Path $repoRoot 'tests/run-tests.ps1'

    Assert-True (Test-Path -LiteralPath $readmePath) 'missing docs/readme.md'
    Assert-True (Test-Path -LiteralPath $developPath) 'missing docs/develop-readme.md'
    Assert-True (Test-Path -LiteralPath $testPath) 'missing tests/run-tests.ps1'
    Assert-True (Test-Path -LiteralPath (Join-Path $repoRoot 'AGENTS.md')) 'missing AGENTS.md'
    Assert-True (Test-Path -LiteralPath (Join-Path $repoRoot 'readme.md')) 'missing readme.md'

    foreach ($name in @('cpp', 'python', 'java', 'rust', 'android', 'vue', 'ts')) {
        Assert-True (Test-Path -LiteralPath (Join-Path $repoRoot "docs/$name/template.md")) "missing docs/$name/template.md"
        Assert-True (Test-Path -LiteralPath (Join-Path $repoRoot "parts/$name.md")) "missing parts/$name.md"
    }

    foreach ($relative in @('VERSION', 'scripts/rules.json', 'parts/common/env-paths.md', 'parts/common/l6-7-zip.md', '.github/workflows/verify.yml')) {
        Assert-True (Test-Path -LiteralPath (Join-Path $repoRoot $relative)) "missing $relative"
    }

    foreach ($name in @('usage', 'v0-v1-v2', 'l1-version', 'l6-3-docs', 'l6-6-version-txt', 'l11-items')) {
        $stale = Join-Path $repoRoot "parts/common/$name-generic.md"
        Assert-True (-not (Test-Path -LiteralPath $stale)) "duplicated fragment still exists: parts/common/$name-generic.md"
    }

    foreach ($name in @('screenshots', 'images', 'diagrams', 'videos')) {
        Assert-True (Test-Path -LiteralPath (Join-Path $repoRoot "cache/$name/.gitkeep")) "missing cache/$name/.gitkeep"
    }

    $readme = [System.IO.File]::ReadAllText($readmePath, [System.Text.Encoding]::UTF8)
    $develop = [System.IO.File]::ReadAllText($developPath, [System.Text.Encoding]::UTF8)

    Assert-True ($readme -match '\u5F00\u53D1\u8005') 'docs/readme.md does not address developers'
    Assert-True ($develop -match '\u5F00\u53D1\u8005') 'docs/develop-readme.md does not address developers'
}

# ---------------------------------------------------------------------------
# Negative checks inside a sandbox copy
# ---------------------------------------------------------------------------
Test-Case 'drifted template is rejected' {
    $box = New-Sandbox
    try {
        $path = Join-Path $box 'docs/cpp/template.md'
        [System.IO.File]::AppendAllText($path, "`n<!-- drift -->`n", $utf8)
        $result = Invoke-RepoScript -Root $box -Relative 'scripts/build-templates.ps1' -ScriptArgs @('-Check')
        Assert-True ($result.ExitCode -ne 0) 'drifted template was not rejected'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'missing L11 section is rejected' {
    $box = New-Sandbox
    try {
        $parts = Join-Path $box 'parts/cpp.md'
        $text = [System.IO.File]::ReadAllText($parts, [System.Text.Encoding]::UTF8)
        $text = [regex]::Replace($text, '(?m)^### L11 .*\r?\n', '')
        [System.IO.File]::WriteAllText($parts, $text, $utf8)

        $build = Invoke-RepoScript -Root $box -Relative 'scripts/build-templates.ps1'
        Assert-True ($build.ExitCode -eq 0) "build failed: $($build.Output)"

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/check-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'missing L11 was not rejected'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'missing Gitee update check is rejected' {
    $box = New-Sandbox
    try {
        $parts = Join-Path $box 'parts/cpp.md'
        $text = [System.IO.File]::ReadAllText($parts, [System.Text.Encoding]::UTF8)
        $text = [regex]::Replace($text, '(?m)^@@include common/l6-8-update\.md\r?\n', '')
        [System.IO.File]::WriteAllText($parts, $text, $utf8)

        $build = Invoke-RepoScript -Root $box -Relative 'scripts/build-templates.ps1'
        Assert-True ($build.ExitCode -eq 0) "build failed: $($build.Output)"

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/check-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'missing update check was not rejected'
        Assert-True ($result.Output -match 'update-check') 'failure reason is not the update-check guard'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'missing DSH plugin contract is rejected' {
    $box = New-Sandbox
    try {
        $parts = Join-Path $box 'parts/ts.md'
        $text = [System.IO.File]::ReadAllText($parts, [System.Text.Encoding]::UTF8)
        $text = [regex]::Replace($text, '(?m)^.*window\.__ModuleLoader__.*\r?\n', '')
        [System.IO.File]::WriteAllText($parts, $text, $utf8)

        $build = Invoke-RepoScript -Root $box -Relative 'scripts/build-templates.ps1'
        Assert-True ($build.ExitCode -eq 0) "build failed: $($build.Output)"

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/check-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'missing plugin contract was not rejected'
        Assert-True ($result.Output -match 'ModuleLoader') 'failure reason is not the plugin-contract guard'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'old fill-in wording is rejected' {
    $box = New-Sandbox
    try {
        $parts = Join-Path $box 'parts/cpp.md'
        $phrase = -join @([char]0x53EA, [char]0x586B, [char]0x5199)  # only fill in
        [System.IO.File]::AppendAllText($parts, "`n$phrase V0`n", $utf8)

        $build = Invoke-RepoScript -Root $box -Relative 'scripts/build-templates.ps1'
        Assert-True ($build.ExitCode -eq 0) "build failed: $($build.Output)"

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/check-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'old fill-in wording was not rejected'
        Assert-True ($result.Output -match 'fill-in') 'failure reason is not the fill-in guard'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'unbalanced conditional is rejected' {
    $box = New-Sandbox
    try {
        $parts = Join-Path $box 'parts/common/usage.md'
        $text = [System.IO.File]::ReadAllText($parts, [System.Text.Encoding]::UTF8)
        $text = $text.Replace("`n@@endif`n", "`n")
        [System.IO.File]::WriteAllText($parts, $text, $utf8)

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/build-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'unbalanced @@if was not rejected'
        Assert-True ($result.Output -match 'matching @@endif|unclosed|Unclosed') 'failure reason is not the conditional guard'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'unknown profile is rejected' {
    $box = New-Sandbox
    try {
        $parts = Join-Path $box 'parts/common/usage.md'
        $text = [System.IO.File]::ReadAllText($parts, [System.Text.Encoding]::UTF8)
        $text = $text.Replace('@@if desktop', '@@if mobile')
        [System.IO.File]::WriteAllText($parts, $text, $utf8)

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/build-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'unknown profile was not rejected'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'missing env path rule is rejected' {
    $box = New-Sandbox
    try {
        # The fragment reaches every template through common/usage.md, so the
        # markers must be removed from the whole parts/ tree, not one file.
        Get-ChildItem -LiteralPath (Join-Path $box 'parts') -Recurse -File -Filter *.md |
            ForEach-Object {
                $text = [System.IO.File]::ReadAllText($_.FullName, [System.Text.Encoding]::UTF8)
                $text = $text.Replace('D:\Develop\Serve', 'D:\Develop\Tools')
                $text = $text.Replace('DEV_SERVE', 'DEV_ROOT')
                [System.IO.File]::WriteAllText($_.FullName, $text, $utf8)
            }

        $build = Invoke-RepoScript -Root $box -Relative 'scripts/build-templates.ps1'
        Assert-True ($build.ExitCode -eq 0) "build failed: $($build.Output)"

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/check-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'missing env path rule was not rejected'
        Assert-True ($result.Output -match 'env-paths') 'failure reason is not the env-paths rule'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'stale VERSION is rejected' {
    $box = New-Sandbox
    try {
        [System.IO.File]::WriteAllText((Join-Path $box 'VERSION'), "9.9.9`n", $utf8)
        $result = Invoke-RepoScript -Root $box -Relative 'scripts/check-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'VERSION mismatch with changelog was not rejected'
        Assert-True ($result.Output -match 'changelog|VERSION') 'failure reason is not the version guard'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'missing Vue no-build rule is rejected' {
    $box = New-Sandbox
    try {
        # U+5F00 U+53D1 U+9636 U+6BB5 U+4E0D U+6267 U+884C = "no build during development"
        $phrase = -join @([char]0x5F00, [char]0x53D1, [char]0x9636, [char]0x6BB5, [char]0x4E0D, [char]0x6267, [char]0x884C)

        $parts = Join-Path $box 'parts/vue.md'
        $text = [System.IO.File]::ReadAllText($parts, [System.Text.Encoding]::UTF8)
        $text = $text.Replace($phrase + ' `npm run build`', '`npm run build`')
        [System.IO.File]::WriteAllText($parts, $text, $utf8)

        $build = Invoke-RepoScript -Root $box -Relative 'scripts/build-templates.ps1'
        Assert-True ($build.ExitCode -eq 0) "build failed: $($build.Output)"

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/check-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'missing Vue no-build rule was not rejected'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'missing MinGW prohibition is rejected' {
    $box = New-Sandbox
    try {
        $parts = Join-Path $box 'parts/cpp.md'
        $lines = [System.IO.File]::ReadAllLines($parts, [System.Text.Encoding]::UTF8)
        $kept = @($lines | Where-Object { $_.IndexOf('MinGW') -lt 0 })
        [System.IO.File]::WriteAllText($parts, ($kept -join "`n") + "`n", $utf8)

        $build = Invoke-RepoScript -Root $box -Relative 'scripts/build-templates.ps1'
        Assert-True ($build.ExitCode -eq 0) "build failed: $($build.Output)"

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/check-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'missing MinGW prohibition was not rejected'
        Assert-True ($result.Output -match 'marker') 'failure reason is not the marker guard'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'stale README version is rejected' {
    $box = New-Sandbox
    try {
        $readme = Join-Path $box 'readme.md'
        $text = [System.IO.File]::ReadAllText($readme, [System.Text.Encoding]::UTF8)
        $version = [System.IO.File]::ReadAllText((Join-Path $box 'VERSION'), [System.Text.Encoding]::UTF8).Trim()
        $text = $text.Replace("v$version", 'v0.0.0')
        [System.IO.File]::WriteAllText($readme, $text, $utf8)

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/check-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'stale README version was not rejected'
        Assert-True ($result.Output -match 'readme\.md states version') 'failure reason is not the README version guard'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'single-month copyright is rejected' {
    $box = New-Sandbox
    try {
        $readme = Join-Path $box 'readme.md'
        $text = [System.IO.File]::ReadAllText($readme, [System.Text.Encoding]::UTF8)
        $text = [regex]::Replace($text, '20\d\d\.\d\d - 20\d\d\.\d\d', '2026.12')
        [System.IO.File]::WriteAllText($readme, $text, $utf8)

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/check-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'single-month copyright was not rejected'
        Assert-True ($result.Output -match 'copyright') 'failure reason is not the copyright guard'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'image in README is rejected' {
    $box = New-Sandbox
    try {
        $readme = Join-Path $box 'readme.md'
        $text = [System.IO.File]::ReadAllText($readme, [System.Text.Encoding]::UTF8)
        $text = $text + "`n<img src=`"docs/images/hero.svg`" alt=`"x`">`n"
        [System.IO.File]::WriteAllText($readme, $text, $utf8)

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/check-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'image in README was not rejected'
        Assert-True ($result.Output -match 'text-only') 'failure reason is not the text-only guard'
    }
    finally {
        Remove-Sandbox $box
    }
}

Test-Case 'old tray tooltip wording is rejected' {
    $box = New-Sandbox
    try {
        # U+6258 U+76D8 U+63D0 U+793A U+FF1A U+540C U+4E3B U+7A97 U+53E3 U+6807 U+9898 U+3002
        $codes = @(
            0x6258, 0x76D8, 0x63D0, 0x793A, 0xFF1A, 0x540C,
            0x4E3B, 0x7A97, 0x53E3, 0x6807, 0x9898, 0x3002
        )
        $line = -join ($codes | ForEach-Object { [char]$_ })
        $parts = Join-Path $box 'parts/common/l4-5-titles.md'
        $text = [System.IO.File]::ReadAllText($parts, [System.Text.Encoding]::UTF8)
        [System.IO.File]::WriteAllText($parts, $text + "`n" + $line + "`n", $utf8)

        $build = Invoke-RepoScript -Root $box -Relative 'scripts/build-templates.ps1'
        Assert-True ($build.ExitCode -eq 0) "build failed: $($build.Output)"

        $result = Invoke-RepoScript -Root $box -Relative 'scripts/check-templates.ps1'
        Assert-True ($result.ExitCode -ne 0) 'retired tray tooltip wording was not rejected'
        Assert-True ($result.Output -match 'must not contain') 'failure reason is not the mustNotContain guard'
    }
    finally {
        Remove-Sandbox $box
    }
}

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
Write-Host ''
if ($script:failed -gt 0) {
    Write-Host "[FAIL] $($script:failed) test(s) failed, $($script:passed) passed."
    exit 1
}

Write-Host "[OK]   $($script:passed) test(s) passed."
exit 0
