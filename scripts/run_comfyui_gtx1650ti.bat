@echo off
REM ============================================================================
REM ComfyUI Launcher toi uu cho NVIDIA GTX 1650 Ti (4GB VRAM) + 16GB RAM
REM Copy file nay vao thu muc goc ComfyUI_windows_portable va chay.
REM
REM Giai thich cac co:
REM   --lowvram            : Giu VRAM trong nguong 4GB, giam loi CUDA Out of Memory
REM   --fp32-vae           : Bat buoc cho dong GTX 16xx de tranh loi anh den / NaN
REM   --preview-method none: Tiet kiem VRAM khi render qua API SketchUp
REM   --listen 127.0.0.1   : Mo API local tren cong 8188 cho plugin SketchUp
REM ============================================================================

if exist ".\python_embeded\python.exe" (
    .\python_embeded\python.exe -s ComfyUI\main.py --windows-standalone-build --lowvram --fp32-vae --preview-method none --listen 127.0.0.1 --port 8188
) else (
    echo Khong tim thay python_embeded\python.exe. Hay dat file nay trong thu muc ComfyUI_windows_portable
    echo Hoac chay thu cong: python main.py --lowvram --fp32-vae --preview-method none --port 8188
    pause
)
