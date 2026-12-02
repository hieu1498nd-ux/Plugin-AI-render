<#
.SYNOPSIS
  Builds an installable SketchUp 2022 .rbz extension archive from src/.
#>
[CmdletBinding()]
param(
  [string]$Version = "1.0.0"
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$SrcDir   = Join-Path $RepoRoot "src"
$DistDir  = Join-Path $RepoRoot "dist"
$RbzPath  = Join-Path $DistDir "SU_AI_Render_v$Version.rbz"

if (-not (Test-Path $SrcDir)) {
  throw "Source directory not found: $SrcDir"
}

New-Item -ItemType Directory -Force -Path $DistDir | Out-Null
if (Test-Path $RbzPath) {
  Remove-Item -Force $RbzPath
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$zip = [System.IO.Compression.ZipFile]::Open($RbzPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
  $files = Get-ChildItem -Path $SrcDir -Recurse -File
  foreach ($file in $files) {
    $relPath = $file.FullName.Substring($SrcDir.Length + 1).Replace('\', '/')
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
      $zip,
      $file.FullName,
      $relPath,
      [System.IO.Compression.CompressionLevel]::Optimal
    ) | Out-Null
  }
} finally {
  $zip.Dispose()
}

$sizeKb = [Math]::Round((Get-Item $RbzPath).Length / 1KB, 1)
Write-Host "Built RBZ successfully: $RbzPath ($sizeKb KB)" -ForegroundColor Green
