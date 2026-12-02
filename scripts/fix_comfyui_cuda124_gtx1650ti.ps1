<#
.SYNOPSIS
  Fixes ComfyUI Desktop v2 CUDA 13.0 crash (cudaErrorNotSupported / access violation)
  on NVIDIA GTX 1650 Ti / drivers 555.x-570.x by switching .venv PyTorch to CUDA 12.4 (cu124)
  and backporting PEP-585 list[...] support in torch._library.infer_schema for comfy_kitchen.
#>
[CmdletBinding()]
param(
  [string]$ComfyInstallRoot = (Join-Path $env:LOCALAPPDATA "Comfy-Desktop\ComfyUI-Installs\ComfyUI")
)

$ErrorActionPreference = "Stop"
$uv = Join-Path $ComfyInstallRoot "standalone-env\uv.exe"
$py = Join-Path $ComfyInstallRoot "ComfyUI\.venv\Scripts\python.exe"
$inferSchema = Join-Path $ComfyInstallRoot "ComfyUI\.venv\Lib\site-packages\torch\_library\infer_schema.py"

if (-not (Test-Path $uv) -or -not (Test-Path $py)) {
  throw "Khong tim thay ComfyUI Desktop v2 tai: $ComfyInstallRoot"
}

Write-Host "[1/3] Installing PyTorch 2.6.0+cu124 (tuong thich driver NVIDIA >= 550)..." -ForegroundColor Cyan
& $uv pip install --python $py --reinstall --index-url https://download.pytorch.org/whl/cu124 torch torchvision torchaudio

Write-Host "[2/3] Patching torch._library.infer_schema for PEP-585 list[...] annotations (comfy_kitchen)..." -ForegroundColor Cyan
$content = Get-Content $inferSchema -Raw
if ($content -notmatch "collections\.abc\.Sequence") {
  $content = $content -replace "import inspect\r?\nimport typing", "import collections.abc`r`nimport inspect`r`nimport typing"
  $content = $content -replace "typing\.List\[typ\],  # type: ignore\[valid-type\]", "collections.abc.Sequence[typ],  # type: ignore[valid-type]`r`n            typing.List[typ],  # type: ignore[valid-type]`r`n            list[typ],  # type: ignore[valid-type]"
  $content = $content -replace 'typing\.List\[Tensor\]: "Tensor\[\]",', 'typing.List[Tensor]: "Tensor[]",`r`n    list[Tensor]: "Tensor[]",'
  Set-Content -Path $inferSchema -Value $content -Encoding UTF8
}

Write-Host "[3/3] Verifying CUDA device..." -ForegroundColor Cyan
& $py -c "import torch; print('torch:', torch.__version__, 'cuda_avail:', torch.cuda.is_available(), 'device:', torch.cuda.get_device_name(0) if torch.cuda.is_available() else 'NONE')"
