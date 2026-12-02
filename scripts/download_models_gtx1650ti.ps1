<#
.SYNOPSIS
  Downloads free, lightweight SD 1.5 architectural rendering models optimized for GTX 1650 Ti (4GB VRAM):
    - Realistic_Vision_V6.0_NV_B1_fp16.safetensors (~2.1 GB) -> checkpoints/
    - control_v11p_sd15_canny_fp16.safetensors (~723 MB)     -> controlnet/
#>
[CmdletBinding()]
param(
  [string]$ModelsRoot = ""
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($ModelsRoot)) {
  $desktopShared = Join-Path $env:LOCALAPPDATA "Comfy-Desktop\ComfyUI-Shared\models"
  if (Test-Path $desktopShared) {
    $ModelsRoot = $desktopShared
  } else {
    throw "Hay truyen duong dan thu muc models cua ComfyUI qua tham so -ModelsRoot (VD: -ModelsRoot D:\ComfyUI_windows_portable\ComfyUI\models)"
  }
}

$ckptDir = Join-Path $ModelsRoot "checkpoints"
$cnDir   = Join-Path $ModelsRoot "controlnet"
New-Item -ItemType Directory -Force -Path $ckptDir, $cnDir | Out-Null

$downloads = @(
  @{
    Name = "ControlNet Canny SD1.5 FP16 (~723 MB)"
    Url  = "https://huggingface.co/comfyanonymous/ControlNet-v1-1_fp16_safetensors/resolve/main/control_v11p_sd15_canny_fp16.safetensors"
    Out  = (Join-Path $cnDir "control_v11p_sd15_canny_fp16.safetensors")
  },
  @{
    Name = "Realistic Vision V6.0 B1 FP16 (~2.1 GB)"
    Url  = "https://huggingface.co/SG161222/Realistic_Vision_V6.0_B1_noVAE/resolve/main/Realistic_Vision_V6.0_NV_B1_fp16.safetensors"
    Out  = (Join-Path $ckptDir "Realistic_Vision_V6.0_NV_B1_fp16.safetensors")
  }
)

foreach ($item in $downloads) {
  Write-Host "Downloading $($item.Name)..." -ForegroundColor Cyan
  curl.exe -L --fail --retry 3 -C - -o "$($item.Out)" "$($item.Url)"
  $mb = [math]::Round((Get-Item $item.Out).Length / 1MB, 1)
  Write-Host "Saved: $($item.Out) ($mb MB)" -ForegroundColor Green
}

Write-Host "`nHoan tat tai model! Hay bam 'Ket noi' trong plugin SketchUp de lam moi danh sach model." -ForegroundColor Cyan
