# Checks the macro without starting it. Used by .github/workflows/check.yml
param([Parameter(Mandatory)][string]$AutoHotkey)
$root = Split-Path $PSScriptRoot
$problems = @()

# every file the macro needs
foreach ($name in 'snipe-macros.ahk', 'animals.txt', 'icon.ico', 'icon.png') {
    if (-not (Test-Path (Join-Path $root $name))) { $problems += "$name is missing" }
}

# mistakes in the code. /validate only reads the script, it does not run it
foreach ($file in Get-ChildItem $root -Filter *.ahk) {
    $out = New-TemporaryFile
    $run = Start-Process $AutoHotkey -ArgumentList '/ErrorStdOut=UTF-8', '/validate', "`"$($file.FullName)`"" -Wait -PassThru -NoNewWindow -RedirectStandardError $out
    if ($run.ExitCode) { $problems += "$($file.Name) has a mistake:`n" + (Get-Content $out -Raw) }
    Remove-Item $out
}

# animal lists: name, zone, range, rarity, income, source and 39 colors, with a tab between them
foreach ($name in 'animals.txt', 'learned.txt') {
    $path = Join-Path $root $name
    if (-not (Test-Path $path)) { continue }
    $number = 0
    foreach ($line in Get-Content $path -Encoding utf8) {
        $number++
        if ($line -eq '' -or $line.StartsWith(';')) { continue }
        $part = $line -split "`t"
        $good = $part.Count -eq 7 -and $part[0] -and $part[1] -and $part[2] -match '^\d+$' -and $part[3] -match '^([1-9]|1[0-4])$' -and
            $part[4] -match '^\d+(\.\d+)?(e\+?\d+)?$' -and $part[5] -and $part[6] -match '^\d+(,\d+){38}$'
        if (-not $good) { $problems += "$name line $number is not right: $($line.Substring(0, [Math]::Min(60, $line.Length)))" }
    }
}

# private things that must never be uploaded
if (Test-Path (Join-Path $root 'settings.ini')) { $problems += 'settings.ini must not be uploaded, it can hold a Discord webhook link' }
foreach ($file in Get-ChildItem $root -Recurse -File -Include *.ahk, *.txt, *.ini, *.md, *.yml, *.ps1) {
    if (Select-String -LiteralPath $file.FullName -Pattern 'discord(app)?\.com/api/(v\d+/)?webhooks/\d{15,}/[\w-]{30,}' -Quiet) { $problems += "$($file.Name) has a Discord webhook link in it" }
}

if ($problems) {
    $problems | ForEach-Object { Write-Host "PROBLEM: $_" }
    exit 1
}
Write-Host 'Everything is fine'
