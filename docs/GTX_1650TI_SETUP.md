# Hướng dẫn cài ComfyUI tối ưu cho GTX 1650 Ti (4GB VRAM, 16GB RAM)

Dòng **GTX 1650 Ti (4GB VRAM)** hoàn toàn chạy được render kiến trúc AI miễn phí trên máy cá nhân với **Stable Diffusion 1.5 + ControlNet Canny** nếu cấu hình đúng cờ VRAM và VAE.

## 1. Cài đặt ComfyUI Portable trên Windows
1. Tải bản **ComfyUI_windows_portable_nvidia.7z** từ trang phát hành chính thức của ComfyUI trên GitHub.
2. Giải nén (bằng 7-Zip) vào ổ đĩa còn trống ít nhất 15–20GB (ví dụ `D:\ComfyUI_windows_portable`).
3. Copy file [`scripts/run_comfyui_gtx1650ti.bat`](../scripts/run_comfyui_gtx1650ti.bat) vào thư mục `ComfyUI_windows_portable` và chạy nó.

> **Lưu ý quan trọng cho GTX 1650 Ti / GTX 16xx**: Luôn giữ cờ `--lowvram --fp32-vae`. Dòng GTX 16-series (kiến trúc Turing không có Tensor Core) dễ gặp lỗi ảnh đen hoàn toàn (NaN) khi decode VAE ở FP16 nếu thiếu `--fp32-vae`.
>
> **Khắc phục lỗi không kết nối được ComfyUI Desktop v2 (`cudaErrorNotSupported` / crash khi mở)**: ComfyUI Desktop v2 bản mới mặc định cài `torch+cu130` (đòi driver NVIDIA ≥ 580). Nếu máy dùng driver 555–570, chạy 1 lần script [`scripts/fix_comfyui_cuda124_gtx1650ti.ps1`](../scripts/fix_comfyui_cuda124_gtx1650ti.ps1) để chuyển sang PyTorch `cu124` (tương thích hoàn toàn với GTX 1650 Ti), sau đó bấm nút **Bật ComfyUI** ngay trong plugin SketchUp.

## 2. Tải Model khuyên dùng cho Kiến trúc (SD 1.5 - nhẹ 4GB VRAM)

### A. Checkpoint (chọn 1 trong các model tả thực sau, ~2GB)
Đặt file `.safetensors` vào thư mục `ComfyUI/models/checkpoints/`:
- **Realistic Vision V6.0 B1** (rất mạnh về ánh sáng, vật liệu kính/bê tông/gỗ)
- **epiCRealism** hoặc **CyberRealistic** (nội thất & ngoại thất sắc nét)
- **XSarchitectural / ArchiVision SD1.5** (chuyên biệt kiến trúc)

### B. ControlNet (giữ chuẩn đường nét, hình khối SketchUp, ~700MB–1.4GB)
Đặt file `.pth` hoặc `.safetensors` vào `ComfyUI/models/controlnet/`:
- `control_v11p_sd15_canny.pth` (dùng trực tiếp với node `Canny` tích hợp sẵn của ComfyUI — **không cần cài thêm Custom Node**!)

## 3. Thông số render tối ưu cho GTX 1650 Ti 4GB
- **Chế độ Workflow**: `SD 1.5 + ControlNet Canny - GTX 1650 Ti 4GB` (hoặc `SD 1.5 Nhanh` nếu chưa tải ControlNet).
- **Độ phân giải**: `512×512` (rất nhanh ~10–20s), `640×448`, hoặc `768×512` (~25–45s). Tránh đặt > `768×768` trực tiếp khi chạy local 4GB VRAM.
- **Sampler / Scheduler**: `dpmpp_2m` + `karras`
- **Steps**: `20 – 24`
- **CFG**: `6.5 – 7.5`
- **Denoise**: `0.60 – 0.72`
- **ControlNet Strength**: `0.72 – 0.82`

## 4. Khi cần render SDXL / FLUX 2K–4K không tốn VRAM máy
Plugin hỗ trợ nhập bất kỳ địa chỉ ComfyUI Server nào trong tab **ComfyUI & Model**:
- Máy khác trong mạng LAN có GPU 12GB–24GB (`http://192.168.1.x:8188`).
- Server ComfyUI tự chạy trên Kaggle / Google Colab / RunPod (chỉ cần dán URL và chọn profile `SDXL` hoặc `Custom Workflow JSON`).
