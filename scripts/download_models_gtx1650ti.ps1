<#
.SYNOPSIS
  Downloads free, lightweight SD 1.5 Pro HD architectural models optimized for GTX 1650 Ti (4GB VRAM):
    - Realistic_Vision_V6.0_NV_B1_fp16.safetensors (~2.0 GB) -> checkpoints/
    - vae-ft-mse-840000-ema-pruned.safetensors     (~320 MB) -> vae/
    - control_v11f1e_sd15_tile_fp16.safetensors    (~689 MB) -> controlnet/
    - control_v11p_sd15_canny_fp16.safetensors     (~689 MB) -> controlnet/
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
$vaeDir  = Join-Path $ModelsRoot "vae"
New-Item -ItemType Directory -Force -Path $ckptDir, $cnDir, $vaeDir | Out-Null

$downloads = @(
  @{
    Name = "VAE ft-mse-840000 (~320 MB)"
    Url  = "https://huggingface.co/stabilityai/sd-vae-ft-mse-original/resolve/main/vae-ft-mse-840000-ema-pruned.safetensors"
    Out  = (Join-Path $vaeDir "vae-ft-mse-840000-ema-pruned.safetensors")
  },
  @{
    Name = "ControlNet Tile SD1.5 FP16 (~689 MB)"
    Url  = "https://huggingface.co/comfyanonymous/ControlNet-v1-1_fp16_safetensors/resolve/main/control_v11f1e_sd15_tile_fp16.safetensors"
    Out  = (Join-Path $cnDir "control_v11f1e_sd15_tile_fp16.safetensors")
  },
  @{
    Name = "ControlNet Canny SD1.5 FP16 (~689 MB)"
    Url  = "https://huggingface.co/comfyanonymous/ControlNet-v1-1_fp16_safetensors/resolve/main/control_v11p_sd15_canny_fp16.safetensors"
    Out  = (Join-Path $cnDir "control_v11p_sd15_canny_fp16.safetensors")
  },
  @{
    Name = "Realistic Vision V6.0 B1 FP16 (~2.0 GB)"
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

Write-Host "`nHoan tat tai du bo model Pro HD! Hay bam 'Ket noi' trong plugin SketchUp." -ForegroundColor Cyan
