# Windows Scripts for mpm Installation

SKILL.md links to this file from Step 1 and Step 4. Follow the **Safety Gate (Windows)** rules in SKILL.md for both scripts:
- Write each script with the **Write file tool**, into the working folder. Copy it exactly.
- Run it with `powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File <absolute-script-path>`, using the run command given in SKILL.md.
- Never use `powershell.exe -Command`, a heredoc, or shell redirection.

## Step 1 - mpm_download.ps1

Write this content to `<working folder>\mpm_download.ps1`:

```powershell
param(
  [Parameter(Mandatory = $true)]
  [string]$Destination
)

# mpm 2026.4 or later is required: Step 4 uses "mpm list"
$minYear = 2026
$minMinor = 4
$needDownload = $true

if (Test-Path -LiteralPath $Destination) {
  $versionText = (& $Destination --version 2>&1 | Out-String)
  if ($versionText -match 'MATLAB Package Manager (\d{4})\.(\d+)') {
    $year = [int]$Matches[1]
    $minor = [int]$Matches[2]
    if (($year -gt $minYear) -or (($year -eq $minYear) -and ($minor -ge $minMinor))) {
      $needDownload = $false
      Write-Host "mpm $year.$minor already present at $Destination"
    } else {
      Write-Host "mpm $year.$minor at $Destination is older than $minYear.$minMinor - downloading a new copy..."
    }
  } else {
    Write-Host "Could not read the mpm version at $Destination - downloading a new copy..."
  }
}

if ($needDownload) {
  Write-Host "Downloading mpm from https://www.mathworks.com/mpm/win64/mpm - this may take a few minutes..."
  Invoke-WebRequest -Uri "https://www.mathworks.com/mpm/win64/mpm" -OutFile $Destination -UseBasicParsing
  if (-not (Test-Path -LiteralPath $Destination)) { throw "mpm download failed: $Destination" }
  Write-Host "mpm downloaded to $Destination"
}
```

## Step 4 - mpm_verify.ps1

Write this content to `<working folder>\mpm_verify.ps1`:

```powershell
param(
  [Parameter(Mandatory = $true)]
  [string]$MpmPath,
  [Parameter(Mandatory = $true)]
  [string]$MatlabRoot,
  [Parameter(Mandatory = $true)]
  [string]$Products
)

Set-StrictMode -Version Latest

# -File mode passes "a,b" as one string; split into an array
$ProductList = $Products -split ',' | ForEach-Object { $_.Trim() }

# A trailing \ would escape the closing quote when PowerShell starts mpm
$MatlabRoot = $MatlabRoot.TrimEnd('\', '/')

Write-Host "Running: `"$MpmPath`" list --matlabroot=`"$MatlabRoot`""

# Native stderr must not become a terminating error, so run mpm with Continue
$ErrorActionPreference = "Continue"
$output = @(& $MpmPath list "--matlabroot=$MatlabRoot" 2>&1 | ForEach-Object { "$_" })
$exitCode = $LASTEXITCODE
$ErrorActionPreference = "Stop"

$output | ForEach-Object { Write-Host $_ }

if ($exitCode -ne 0) { throw "mpm list failed with exit code $exitCode" }
if ($output -match 'No MathWorks products found') { throw "mpm list found no MathWorks products in $MatlabRoot" }

# Item names are the lines between a dashed separator line and the next blank line
$listed = @()
$inList = $false
foreach ($line in $output) {
  $t = $line.Trim()
  if ($t -match '^-{10,}$') { $inList = $true; continue }
  if ($t -eq '') { $inList = $false; continue }
  if ($inList) { $listed += $t }
}
if ($listed.Count -eq 0) { throw "Could not read any installed items from the mpm list output" }

$missing = @()
foreach ($product in $ProductList) {
  $name = ($product -replace '^product\.', '') -replace '_', ' '
  # -ccontains is case-sensitive, like the exact match on Linux and macOS
  if ($listed -ccontains $name) {
    Write-Host "Verified: $name"
  } else {
    Write-Host "Not found: $name"
    $missing += $name
  }
}
if ($missing.Count -gt 0) { throw "Requested items not installed: $($missing -join ', ')" }
Write-Host "All requested items verified."
```

----

Copyright 2026 The MathWorks, Inc.

----

