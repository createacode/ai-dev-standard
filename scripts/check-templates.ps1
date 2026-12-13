#requires -Version 5.1
<#
.SYNOPSIS
    Validate the repository against the rules in scripts/rules.json.

.DESCRIPTION
    The script itself is generic: every template list, Chinese keyword and
    threshold lives in scripts/rules.json, so adding a language only means
    editing that file. This file stays ASCII-only on purpose, because Windows
    PowerShell 5.1 reads BOM-less scripts with the ANSI code page.

    Checks: generated templates in sync, headings and cross references,
    placeholders, conversation-first protocol, user-facing README rules,
    language markers, database scope, UI requirements, Gitee update check,
    Vue npm policy, DSH plugin contract, cross-cutting product rules
    (env paths, release zip, screening README, session version commits),
    local links, required files, ASCII-only scripts, version consistency.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File scripts/check-templates.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$script:fail = 0
$script:warn = 0

function Fail([string]$Message) {
    Write-Host "[FAIL] $Message"
    $script:fail++
}

function Warn([string]$Message) {
    Write-Host "[WARN] $Message"
    $script:warn++
}

function Ok([string]$Message) {
    Write-Host "[OK]   $Message"
}

function Read-Utf8([string]$Path) {
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

$rulesPath = Join-Path $PSScriptRoot 'rules.json'
if (-not (Test-Path -LiteralPath $rulesPath)) {
    Fail 'Missing scripts/rules.json'
    Write-Host '[FAIL] 1 check(s) failed, 0 warning(s).'
    exit 1
}
$rules = ConvertFrom-Json (Read-Utf8 $rulesPath)
$allTemplates = @($rules.templates | ForEach-Object { $_.file })

# ---------------------------------------------------------------------------
# 1. docs/<language>/template.md must match parts/
# ---------------------------------------------------------------------------
try {
    & (Join-Path $PSScriptRoot 'build-templates.ps1') -Check
    if ($LASTEXITCODE -ne 0) {
        $script:fail++
    }
}
catch {
    Fail "build-templates.ps1 failed: $_"
}

# ---------------------------------------------------------------------------
# 2. Template structure and content rules
# ---------------------------------------------------------------------------
foreach ($entry in $rules.templates) {
    $relative = $entry.file
    $path = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $path)) {
        Fail "Missing template: $relative"
        continue
    }

    $bytes = [System.IO.File]::ReadAllBytes($path)
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        Fail "$relative starts with a UTF-8 BOM"
    }

    $text = Read-Utf8 $path

    if (-not $text.EndsWith("`n")) {
        Fail "$relative does not end with a newline"
    }

    if ($text -match '(?m)^\s*@@(include|if|else|endif)\b') {
        Fail "$relative contains an unresolved @@ directive"
    }

    $headingIds = @()
    foreach ($match in [regex]::Matches($text, '(?m)^#{2,4}\s+((?:L|V)\d+(?:\.\d+)?)\b')) {
        $headingIds += $match.Groups[1].Value
    }

    foreach ($id in $rules.requiredHeadings) {
        if ($headingIds -notcontains $id) {
            Fail "$relative is missing heading $id"
        }
    }

    $body = [regex]::Replace($text, '(?m)^#{2,4}\s+.*$', '')
    $references = @(
        [regex]::Matches($body, '(?<![A-Za-z0-9_])L(\d+(?:\.\d+)?)(?![\d.])') |
            ForEach-Object { "L$($_.Groups[1].Value)" } |
            Sort-Object -Unique
    )
    foreach ($reference in $references) {
        if ($headingIds -notcontains $reference) {
            Fail "$relative references a missing section: $reference"
        }
    }

    $placeholders = @(
        [regex]::Matches($text, '\{\{([A-Za-z0-9_.]+)\}\}') |
            ForEach-Object { $_.Groups[1].Value } |
            Sort-Object -Unique
    )
    foreach ($placeholder in $placeholders) {
        if ($rules.allowedPlaceholders -notcontains $placeholder) {
            Fail "$relative uses an unknown placeholder: {{$placeholder}}"
        }
    }

    foreach ($name in $rules.protocolPhrases.PSObject.Properties.Name) {
        if ($text -notmatch [regex]::Escape($rules.protocolPhrases.$name)) {
            Fail "$relative is missing the conversation-first protocol: $name"
        }
    }

    foreach ($phrase in $rules.forbiddenPhrases) {
        if ($text -match [regex]::Escape($phrase)) {
            Fail "$relative still contains the removed fill-in-the-form wording"
        }
    }

    if ($text -notmatch [regex]::Escape($rules.userFacingPhrase)) {
        Fail "$relative is missing the user-facing README rule"
    }

    if ($text -notmatch [regex]::Escape($rules.developerDocRef)) {
        Fail "$relative is missing $($rules.developerDocRef)"
    }

    if ($text -match $rules.staleYearPattern) {
        Fail "$relative still contains a stale year-month"
    }

    if ($text -match $rules.hardcodedCopyrightPattern) {
        Fail "$relative hard-codes a copyright year-month"
    }

    $checklistCount = ([regex]::Matches($text, '(?m)^- \[ \]')).Count
    if ($checklistCount -lt $rules.minChecklistItems) {
        Fail "$relative has only $checklistCount checklist items (expected at least $($rules.minChecklistItems))"
    }

    $trailing = ([regex]::Matches($text, '(?m)[ \t]+$')).Count
    if ($trailing -gt 0) {
        Warn "$relative has $trailing line(s) with trailing whitespace"
    }

    $longLines = @($text -split "`n" | Where-Object { $_.Length -gt $rules.maxLineLength }).Count
    if ($longLines -gt 0) {
        Warn "$relative has $longLines line(s) longer than $($rules.maxLineLength) characters"
    }

    Ok "$relative structure is valid"
}

# ---------------------------------------------------------------------------
# 3. Per-language delivery markers
# ---------------------------------------------------------------------------
foreach ($entry in $rules.templates) {
    $path = Join-Path $root $entry.file
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $text = Read-Utf8 $path
    $missing = @()
    foreach ($marker in $entry.markers) {
        if ($text -notmatch [regex]::Escape($marker)) {
            $missing += $marker
        }
    }
    if ($missing.Count -gt 0) {
        Fail ("$($entry.file) is missing required marker: " + ($missing -join ', '))
    }
    else {
        Ok "$($entry.file) contains its delivery markers"
    }
}

# ---------------------------------------------------------------------------
# 4. Database scope: only Java (and Android via the API) may depend on MySQL
# ---------------------------------------------------------------------------
foreach ($relative in $rules.noDatabaseTemplates) {
    $path = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $text = Read-Utf8 $path
    if ($text -match $rules.databaseLeakPattern) {
        Fail "$relative must not depend on MySQL or sqlx"
    }
    else {
        Ok "$relative has no database dependency"
    }
}

# ---------------------------------------------------------------------------
# 5. UI templates must carry the modern, clean design requirement
# ---------------------------------------------------------------------------
foreach ($relative in $rules.uiTemplates) {
    $path = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $text = Read-Utf8 $path
    $missing = @()
    foreach ($phrase in $rules.uiPhrases) {
        if ($text -notmatch [regex]::Escape($phrase)) {
            $missing += $phrase
        }
    }
    if ($missing.Count -gt 0) {
        Fail ("$relative is missing the modern UI / skeleton requirement: " + ($missing -join ', '))
    }
    else {
        Ok "$relative contains the modern UI / skeleton requirement"
    }
}

# ---------------------------------------------------------------------------
# 6. Gitee update check: required for installable packages, forbidden elsewhere
# ---------------------------------------------------------------------------
foreach ($relative in $rules.updateCheckTemplates) {
    $path = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $text = Read-Utf8 $path
    $missing = @()
    foreach ($marker in $rules.updateCheckMarkers) {
        if ($text -notmatch [regex]::Escape($marker)) {
            $missing += $marker
        }
    }
    if ($missing.Count -gt 0) {
        Fail ("$relative is missing the Gitee update-check rule: " + ($missing -join ', '))
    }
    else {
        Ok "$relative implements the Gitee update-check rule"
    }
}

foreach ($relative in $rules.noUpdateCheckTemplates) {
    $path = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $path)) { continue }
    $text = Read-Utf8 $path
    if ($text -match $rules.noUpdateCheckPattern) {
        Fail "$relative must not include the Gitee update-check rule"
    }
    else {
        Ok "$relative has no Gitee update-check dependency"
    }
}

# ---------------------------------------------------------------------------
# 7. Vue never runs npm; the user previews with serve and decides on build
# ---------------------------------------------------------------------------
$vuePath = Join-Path $root $rules.vueTemplate
if (Test-Path -LiteralPath $vuePath) {
    $vue = Read-Utf8 $vuePath
    $missing = @()
    foreach ($phrase in @($rules.vueNoNpmPhrase, $rules.vueNoBuildPhrase)) {
        if ($vue -notmatch [regex]::Escape($phrase)) { $missing += $phrase }
    }
    if ($missing.Count -gt 0) {
        Fail 'docs/vue/template.md does not state the no-npm / no-dev-build rule'
    }
    else {
        Ok 'docs/vue/template.md keeps the no-npm and no-dev-build rule'
    }
}

# ---------------------------------------------------------------------------
# 8. DSH plugin contract and the no-self-update rule
# ---------------------------------------------------------------------------
$tsPath = Join-Path $root $rules.tsTemplate
if (Test-Path -LiteralPath $tsPath) {
    $ts = Read-Utf8 $tsPath
    $missing = @()
    foreach ($marker in $rules.tsContract) {
        if ($ts -notmatch [regex]::Escape($marker)) { $missing += $marker }
    }
    $tsOk = $true
    if ($missing.Count -gt 0) {
        Fail ('docs/ts/template.md is missing the DSH plugin contract: ' + ($missing -join ', '))
        $tsOk = $false
    }
    if ($ts -notmatch [regex]::Escape($rules.tsNoSelfUpdatePhrase)) {
        Fail 'docs/ts/template.md does not forbid plugin self-update'
        $tsOk = $false
    }
    if ($ts -match $rules.tsImportPattern) {
        Fail 'docs/ts/template.md imports a @deepseek-ai package instead of using ctx'
        $tsOk = $false
    }
    if ($tsOk) {
        Ok 'docs/ts/template.md keeps the plugin contract and the no-self-update rule'
    }
}

# ---------------------------------------------------------------------------
# 9. Cross-cutting product rules (env paths, release zip, screening README,
#    session version commits, single-layer archive layout)
# ---------------------------------------------------------------------------
foreach ($rule in $rules.crossRules) {
    if ($rule.files -eq 'all') {
        $files = $allTemplates
    }
    else {
        $files = @($rule.files)
    }

    $broken = @()
    foreach ($relative in $files) {
        $path = Join-Path $root $relative
        if (-not (Test-Path -LiteralPath $path)) {
            $broken += "$relative (missing)"
            continue
        }
        $text = Read-Utf8 $path
        foreach ($phrase in $rule.mustContain) {
            if ($text -notmatch [regex]::Escape($phrase)) {
                $broken += "$relative (missing '$phrase')"
            }
        }
        if ($rule.PSObject.Properties.Name -contains 'mustNotContain') {
            foreach ($phrase in $rule.mustNotContain) {
                if ($text -match [regex]::Escape($phrase)) {
                    $broken += "$relative (must not contain '$phrase')"
                }
            }
        }
    }

    if ($broken.Count -gt 0) {
        Fail ("rule '$($rule.id)' is not implemented: " + ($broken -join '; '))
    }
    else {
        Ok "rule '$($rule.id)' is implemented in $($files.Count) template(s)"
    }
}

# ---------------------------------------------------------------------------
# 10. Android guide: no dead references, TOC step labels must match headings
# ---------------------------------------------------------------------------
$guidePath = Join-Path $root $rules.androidGuide
if (-not (Test-Path -LiteralPath $guidePath)) {
    Fail "Missing guide: $($rules.androidGuide)"
}
else {
    $guide = Read-Utf8 $guidePath

    if ($guide -match 'test\\set-user-path') {
        Fail 'docs/android/environment.md references a removed helper script'
    }
    if ($guide -match 'test\\verify-android-env') {
        Fail 'docs/android/environment.md references a removed helper script'
    }
    if ($guide -match '(?m)setx\s+\w+\s+""') {
        Fail 'docs/android/environment.md still documents setx VAR with an empty value'
    }

    $headingSteps = @(
        [regex]::Matches($guide, '(?m)^##\s+\u7B2C(.+?)\u6B65') |
            ForEach-Object { $_.Groups[1].Value }
    )
    $tableSteps = @(
        [regex]::Matches($guide, '(?m)^\|\s*\u7B2C(.+?)\u6B65\s*\|') |
            ForEach-Object { $_.Groups[1].Value }
    )

    if ($headingSteps.Count -eq 0) {
        Fail 'docs/android/environment.md has no step headings'
    }
    elseif (($headingSteps -join ',') -ne ($tableSteps -join ',')) {
        Fail ("Step overview [$($tableSteps -join ',')] does not match headings [$($headingSteps -join ',')]")
    }
    else {
        Ok "docs/android/environment.md has $($headingSteps.Count) steps, TOC matches headings"
    }
}

# ---------------------------------------------------------------------------
# 11. Local markdown links must resolve
# ---------------------------------------------------------------------------
foreach ($relative in $rules.docFiles) {
    $path = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $path)) {
        Fail "Missing document: $relative"
        continue
    }

    $directory = Split-Path -Parent $path
    $text = Read-Utf8 $path
    $broken = 0

    foreach ($match in [regex]::Matches($text, '\]\(\s*<?([^)>\s]+)>?\s*\)')) {
        $target = $match.Groups[1].Value
        if ($target -match '^(https?:|mailto:|#)') {
            continue
        }
        $target = $target.Split('#')[0]
        if ([string]::IsNullOrWhiteSpace($target)) {
            continue
        }
        $full = Join-Path $directory $target
        if (-not (Test-Path -LiteralPath $full)) {
            Fail "$relative has a broken link: $target"
            $broken++
        }
    }

    if ($broken -eq 0) {
        Ok "$relative local links resolve"
    }
}

# ---------------------------------------------------------------------------
# 12. Required files, removed duplicates, legacy paths, root markdown
# ---------------------------------------------------------------------------
foreach ($relative in $rules.requiredFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $relative))) {
        Fail "Missing required file: $relative"
    }
}

foreach ($relative in $rules.removedFiles) {
    if (Test-Path -LiteralPath (Join-Path $root $relative)) {
        Fail "Duplicated fragment still exists: $relative"
    }
}

foreach ($file in Get-ChildItem -LiteralPath $root -File -Filter '*.md') {
    if ($rules.allowedRootMarkdown -notcontains $file.Name) {
        Warn "Unexpected markdown file at repository root: $($file.Name)"
    }
}

foreach ($relative in $rules.legacyPaths) {
    if (Test-Path -LiteralPath (Join-Path $root $relative)) {
        Fail "Legacy path still exists: $relative"
    }
}

Ok 'required files, removed duplicates and legacy paths are clean'

# ---------------------------------------------------------------------------
# 13. Repository README, developer docs, ASCII scripts, conversation example
# ---------------------------------------------------------------------------
$readmePath = Join-Path $root $rules.repositoryReadme
if (Test-Path -LiteralPath $readmePath) {
    $readme = Read-Utf8 $readmePath
    foreach ($phrase in $rules.repositoryReadmeBannedPhrases) {
        if ($readme -match [regex]::Escape($phrase)) {
            Fail 'readme.md still asks users to fill in the requirement area'
        }
    }
    $missing = @()
    foreach ($phrase in $rules.repositoryReadmePhrases) {
        if ($readme -notmatch [regex]::Escape($phrase)) { $missing += $phrase }
    }
    if ($missing.Count -gt 0) {
        Fail ('readme.md is missing: ' + ($missing -join ', '))
    }
    else {
        Ok 'readme.md keeps the conversation-first, user-facing role'
    }

    # The version printed on the landing page and the copyright span must not rot.
    if ($rules.PSObject.Properties.Name -contains 'readmeVersionLabel') {
        $label = [string]$rules.readmeVersionLabel
        if ($label -ne '') {
            $hit = [regex]::Match($readme, ([regex]::Escape($label) + '[^\r\n]*?(\d+\.\d+\.\d+)'))
            if (-not $hit.Success) {
                Fail "readme.md does not state a version after '$label'"
            }
            else {
                $versionFile = Join-Path $root $rules.versionFile
                if (Test-Path -LiteralPath $versionFile) {
                    $actual = (Read-Utf8 $versionFile).Trim()
                    if ($hit.Groups[1].Value -ne $actual) {
                        Fail "readme.md states version $($hit.Groups[1].Value) but $($rules.versionFile) is $actual"
                    }
                    else {
                        Ok "readme.md version $actual matches $($rules.versionFile)"
                    }
                }
            }
        }
    }
    if ($rules.PSObject.Properties.Name -contains 'readmeCopyrightPattern') {
        $pattern = [string]$rules.readmeCopyrightPattern
        if ($pattern -ne '' -and $readme -notmatch $pattern) {
            Fail 'readme.md copyright must span first release to latest month (YYYY.MM - YYYY.MM)'
        }
        elseif ($pattern -ne '') {
            Ok 'readme.md copyright spans first release to latest month'
        }
    }

    # The landing page must stay readable by a model: no images, text only.
    if ($rules.PSObject.Properties.Name -contains 'readmeImagePattern') {
        $imagePattern = [string]$rules.readmeImagePattern
        if ($imagePattern -ne '' -and $readme -match $imagePattern) {
            Fail 'readme.md must stay text-only; images cannot be read by a model'
        }
        elseif ($imagePattern -ne '') {
            Ok 'readme.md is text-only and machine-readable'
        }
    }
}

foreach ($relative in $rules.developerDocs) {
    $path = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $path)) {
        Fail "Missing developer document: $relative"
        continue
    }
    if ((Read-Utf8 $path) -notmatch [regex]::Escape($rules.developerPhrase)) {
        Fail "$relative does not address developers"
    }
    else {
        Ok "$relative addresses developers"
    }
}

foreach ($relative in $rules.scriptFiles) {
    $path = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $path)) {
        Fail "Missing script: $relative"
        continue
    }
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $nonAscii = @($bytes | Where-Object { $_ -gt 127 }).Count
    if ($nonAscii -gt 0) {
        Fail "$relative is not ASCII-only (found $nonAscii non-ASCII bytes)"
    }
    else {
        Ok "$relative is ASCII-only"
    }
}

$examplePath = Join-Path $root $rules.conversationExample
if (-not (Test-Path -LiteralPath $examplePath)) {
    Fail 'Missing conversation example'
}
else {
    $example = Read-Utf8 $examplePath
    $missing = @()
    foreach ($phrase in $rules.conversationExamplePhrases) {
        if ($example -notmatch [regex]::Escape($phrase)) { $missing += $phrase }
    }
    if ($missing.Count -gt 0) {
        Fail 'docs/examples/conversation.md does not show a requirement digest'
    }
    else {
        Ok 'conversation example shows natural language and a requirement digest'
    }
}

# ---------------------------------------------------------------------------
# 14. AI navigation and cache layout
# ---------------------------------------------------------------------------
$agentsPath = Join-Path $root 'AGENTS.md'
if (-not (Test-Path -LiteralPath $agentsPath)) {
    Fail 'Missing AGENTS.md'
}
else {
    $agents = Read-Utf8 $agentsPath
    $missing = @()
    foreach ($language in $rules.agentLanguages) {
        if ($agents -notmatch [regex]::Escape($language)) { $missing += $language }
    }
    foreach ($phrase in $rules.agentPhrases) {
        if ($agents -notmatch [regex]::Escape($phrase)) { $missing += $phrase }
    }
    if ($missing.Count -gt 0) {
        Fail ('AGENTS.md is missing: ' + ($missing -join ', '))
    }
    else {
        Ok 'AGENTS.md covers seven routes and the docs/cache layout'
    }
}

foreach ($relative in $rules.cacheDirs) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $relative))) {
        Fail "Missing cache directory: $relative"
    }
}

$cacheRoot = Join-Path $root 'cache'
if (Test-Path -LiteralPath $cacheRoot) {
    $looseFiles = @(Get-ChildItem -LiteralPath $cacheRoot -File -Force)
    if ($looseFiles.Count -gt 0) {
        Fail 'cache/ root contains loose files; move them into a type subdirectory'
    }
    else {
        Ok 'cache/ resources are grouped in type subdirectories'
    }
}

# ---------------------------------------------------------------------------
# 15. VERSION file, changelog entry and Git tags must agree
# ---------------------------------------------------------------------------
$versionPath = Join-Path $root $rules.versionFile
if (-not (Test-Path -LiteralPath $versionPath)) {
    Fail "Missing $($rules.versionFile)"
}
else {
    $version = (Read-Utf8 $versionPath).Trim()
    if ($version -notmatch $rules.versionPattern) {
        Fail "$($rules.versionFile) is not semantic (MAJOR.MINOR.PATCH): $version"
    }
    else {
        $changelogPath = Join-Path $root $rules.changelogFile
        if (Test-Path -LiteralPath $changelogPath) {
            $changelog = Read-Utf8 $changelogPath
            $anchorIndex = $changelog.IndexOf($rules.changelogAnchor)
            if ($anchorIndex -lt 0) {
                Fail "$($rules.changelogFile) has no changelog anchor"
            }
            else {
                $tail = $changelog.Substring($anchorIndex)
                $entry = [regex]::Match($tail, $rules.changelogEntryPattern)
                if (-not $entry.Success) {
                    Fail "$($rules.changelogFile) has no changelog entry with a semantic version"
                }
                elseif ($entry.Groups[1].Value -ne $version) {
                    Fail "$($rules.changelogFile) latest entry is $($entry.Groups[1].Value) but VERSION is $version"
                }
                else {
                    Ok "VERSION $version matches the latest changelog entry"
                }
            }
        }
    }
}

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
Write-Host ''
if ($script:fail -gt 0) {
    Write-Host "[FAIL] $($script:fail) check(s) failed, $($script:warn) warning(s)."
    exit 1
}

Write-Host "[OK]   All checks passed ($($script:warn) warning(s))."
exit 0
