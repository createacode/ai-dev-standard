#requires -Version 5.1
<#
.SYNOPSIS
    Build the paste-ready prompt templates in docs/<language>/template.md from the parts/ fragments.

.DESCRIPTION
    Every language template in parts/ (cpp, python, java, rust, android, vue, ts)
    includes shared fragments from parts/common/ with lines of the form:
    @@include common/name.md

    A fragment may carry conditional text for two profiles:

        @@if desktop ... @@else ... @@endif

    "desktop" covers C++ / Python (exe, installer, tray, single instance);
    "generic" covers Java / Rust / Android / Vue / TS plugin. Directives may sit
    on their own line or inline in a paragraph, and may be nested.

    Output is always UTF-8 without BOM and LF line endings, so builds are
    reproducible and diffs stay clean.

.PARAMETER Check
    Verify that docs/<language>/template.md is in sync with parts/ without writing files.
    Exits with code 1 when a generated file is missing or out of date.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/build-templates.ps1

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/build-templates.ps1 -Check
#>
[CmdletBinding()]
param(
    [switch]$Check
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$partsDir = Join-Path $root 'parts'
$outDir = Join-Path $root 'docs'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$allowedProfiles = @('desktop', 'generic')

function Expand-Template {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [string[]]$Stack = @()
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing template fragment: $Path"
    }

    $full = (Resolve-Path -LiteralPath $Path).Path
    if ($Stack -contains $full) {
        throw "Circular include detected: $full"
    }

    $lines = Get-Content -LiteralPath $full -Encoding UTF8
    $result = New-Object System.Collections.Generic.List[string]

    foreach ($line in $lines) {
        if ($line -match '^\s*@@include\s+(.+?)\s*$') {
            $relative = $Matches[1].Replace('\', '/')
            $child = Join-Path $partsDir $relative
            $expanded = Expand-Template -Path $child -Stack ($Stack + $full)
            foreach ($item in $expanded) {
                $result.Add($item)
            }
        }
        else {
            $result.Add($line)
        }
    }

    return $result.ToArray()
}

function Expand-Conditional {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Profile,
        [Parameter(Mandatory = $true)][string]$Source
    )

    # A directive that owns its whole line keeps the line break that precedes it
    # and absorbs the one that follows, so expanding it never leaves a blank line.
    $flat = [regex]::Replace($Text, '(?m)\r?\n[ \t]*@@(if\s+(?:desktop|generic)|else|endif)[ \t]*\r?\n', "`n@@`$1")
    $chunks = [regex]::Split($flat, '(@@if\s+(?:desktop|generic)|@@else|@@endif)')

    $builder = New-Object System.Text.StringBuilder
    $frames = New-Object System.Collections.Generic.Stack[hashtable]
    $active = $true

    foreach ($chunk in $chunks) {
        if ($chunk -match '^@@if\s+(\w+)$') {
            $name = $Matches[1]
            if ($allowedProfiles -notcontains $name) {
                throw "$Source uses an unknown profile in @@if: $name"
            }
            $matched = ($name -eq $Profile)
            $frames.Push(@{ Parent = $active; Matched = $matched })
            $active = $active -and $matched
        }
        elseif ($chunk -eq '@@else') {
            if ($frames.Count -eq 0) {
                throw "$Source has an @@else without a matching @@if"
            }
            $frame = $frames.Peek()
            $active = $frame.Parent -and (-not $frame.Matched)
        }
        elseif ($chunk -eq '@@endif') {
            if ($frames.Count -eq 0) {
                throw "$Source has an @@endif without a matching @@if"
            }
            $frame = $frames.Pop()
            $active = $frame.Parent
        }
        else {
            if ($active) {
                [void]$builder.Append($chunk)
            }
        }
    }

    if ($frames.Count -gt 0) {
        throw "$Source has an @@if without a matching @@endif"
    }

    return $builder.ToString()
}

if (-not (Test-Path -LiteralPath $outDir)) {
    New-Item -ItemType Directory -Path $outDir | Out-Null
}

$sources = [ordered]@{
    'cpp'     = @{ Path = Join-Path $partsDir 'cpp.md';     Profile = 'desktop' }
    'python'  = @{ Path = Join-Path $partsDir 'python.md';  Profile = 'desktop' }
    'java'    = @{ Path = Join-Path $partsDir 'java.md';    Profile = 'generic' }
    'rust'    = @{ Path = Join-Path $partsDir 'rust.md';    Profile = 'generic' }
    'android' = @{ Path = Join-Path $partsDir 'android.md'; Profile = 'generic' }
    'vue'     = @{ Path = Join-Path $partsDir 'vue.md';     Profile = 'generic' }
    'ts'      = @{ Path = Join-Path $partsDir 'ts.md';      Profile = 'generic' }
}

$failed = $false

foreach ($name in $sources.Keys) {
    $source = $sources[$name].Path
    $profile = $sources[$name].Profile

    if (-not (Test-Path -LiteralPath $source)) {
        Write-Host "[FAIL] Missing template source: $source"
        $failed = $true
        continue
    }

    try {
        $merged = (Expand-Template -Path $source) -join "`n"
        $text = Expand-Conditional -Text $merged -Profile $profile -Source $name
        # Collapse blank lines left behind by skipped branches; keeps markdown clean.
        $text = [regex]::Replace($text, '\n{3,}', "`n`n")
        $text = $text.TrimEnd("`n") + "`n"
    }
    catch {
        Write-Host "[FAIL] $name build failed: $($_.Exception.Message)"
        $failed = $true
        continue
    }

    if (-not $text.EndsWith("`n")) {
        $text += "`n"
    }

    $destDir = Join-Path $outDir $name
    if (-not (Test-Path -LiteralPath $destDir)) {
        New-Item -ItemType Directory -Path $destDir | Out-Null
    }
    $dest = Join-Path $destDir 'template.md'

    if ($Check) {
        if (-not (Test-Path -LiteralPath $dest)) {
            Write-Host "[FAIL] Missing generated file: $dest"
            $failed = $true
            continue
        }

        $current = [System.IO.File]::ReadAllText($dest, $utf8)
        if ($current -ne $text) {
            Write-Host "[FAIL] $dest is out of date; run scripts/build-templates.ps1"
            $failed = $true
        }
        else {
            Write-Host "[OK]   $dest is in sync"
        }
    }
    else {
        [System.IO.File]::WriteAllText($dest, $text, $utf8)
        $lineCount = ($text -split "`n").Count - 1
        Write-Host "[OK]   Wrote $dest ($lineCount lines, profile=$profile)"
    }
}

# A language removed from $sources must not keep a stale generated directory.
if (Test-Path -LiteralPath $outDir) {
    foreach ($dir in Get-ChildItem -LiteralPath $outDir -Directory) {
        if ($sources.Keys -notcontains $dir.Name) {
            if (Test-Path -LiteralPath (Join-Path $dir.FullName 'template.md')) {
                Write-Host "[FAIL] Stale generated directory: docs/$($dir.Name) has no source in parts/"
                $failed = $true
            }
        }
    }
}

if ($failed) {
    exit 1
}

exit 0
