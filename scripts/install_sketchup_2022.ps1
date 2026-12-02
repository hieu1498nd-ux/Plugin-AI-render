<#
.SYNOPSIS
  Installs the AI Render Studio plugin directly into SketchUp 2022 Pro Plugins folder.
#>
[CmdletBinding()]
param(
  [string]$PluginsDir = (Join-Path $env:APPDATA "SketchUp\SketchUp 2022\SketchUp\Plugins")
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$SrcDir   = Join-Path $RepoRoot "src"

if (-not (Test-Path $PluginsDir)) {
  New-Item -ItemType Directory -Force -Path $PluginsDir | Out-Null
}

$targetLoader = Join-Path $PluginsDir "su_ai_render.rb"
$targetFolder = Join-Path $PluginsDir "su_ai_render"

if (Test-Path $targetFolder) {
  Remove-Item -Recurse -Force $targetFolder
}

Copy-Item -Force (Join-Path $SrcDir "su_ai_render.rb") $targetLoader
Copy-Item -Recurse -Force (Join-Path $SrcDir "su_ai_render") $targetFolder

Write-Host "Installed AI Render Studio into: $PluginsDir" -ForegroundColor Green
Write-Host "Hay khoi dong lai SketchUp 2022 Pro va mo Extensions -> AI Render Studio (ComfyUI)." -ForegroundColor Cyan
