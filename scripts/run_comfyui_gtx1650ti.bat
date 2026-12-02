@echo off
REM ============================================================================
REM ComfyUI Launcher toi uu cho NVIDIA GTX 1650 Ti (4GB VRAM) + 16GB RAM
REM Tu dong phat hien ComfyUI Desktop v2 hoac ComfyUI Portable tren Windows.
REM
REM Cac co quan trong:
REM   --lowvram            : Giu VRAM trong nguong 4GB, giam loi Out of Memory
REM   --fp32-vae           : Bat buoc cho GTX 16xx de tranh loi anh den / NaN
REM   --preview-method none: Tiet kiem VRAM khi render qua API SketchUp
REM   --listen 127.0.0.1   : Mo API local tren cong 8188 cho plugin SketchUp
REM ============================================================================

set DESKTOP_DIR=%LOCALAPPDATA%\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI
set DESKTOP_PY=%DESKTOP_DIR%\.venv\Scripts\python.exe
set SHARED_DIR=%LOCALAPPDATA%\Comfy-Desktop\ComfyUI-Shared

if exist "%DESKTOP_PY%" (
    echo [SUAiRender] Phat hien ComfyUI Desktop v2: %DESKTOP_DIR%
    cd /d "%DESKTOP_DIR%"
    "%DESKTOP_PY%" -s "%DESKTOP_DIR%\main.py" --lowvram --fp32-vae --preview-method none --listen 127.0.0.1 --port 8188 --output-directory "%SHARED_DIR%\output" --input-directory "%SHARED_DIR%\input"
    goto :done
)

if exist ".\python_embeded\python.exe" (
    echo [SUAiRender] Phat hien ComfyUI Portable.
    .\python_embeded\python.exe -s ComfyUI\main.py --windows-standalone-build --lowvram --fp32-vae --preview-method none --listen 127.0.0.1 --port 8188
    goto :done
)

echo Khong tim thay ComfyUI Desktop hoac ComfyUI Portable!
echo Hay cai ComfyUI hoac dat file nay trong thu muc ComfyUI_windows_portable.

:done
if errorlevel 1 pause
