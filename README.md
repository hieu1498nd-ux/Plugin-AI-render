# Plugin AI Render for SketchUp 2022 Pro (ComfyUI)

Plugin render kiến trúc bằng AI hoàn toàn miễn phí, mã nguồn mở dành cho **SketchUp 2022 Pro**, kết nối trực tiếp tới **ComfyUI** (chạy local trên GPU cá nhân hoặc server ComfyUI từ xa) — không tính credit, không giới hạn lượt render.

## Mục tiêu dự án
- Tích hợp mượt vào **SketchUp 2022 Pro** (Ruby 2.7 + `UI::HtmlDialog`, không cần cài gem bên ngoài).
- Chụp trực tiếp viewport SketchUp và gửi tới **ComfyUI API** (`/upload/image`, `/prompt`, `/history`, `/view`).
- Tối ưu sẵn cấu hình cho **GTX 1650 Ti (4GB VRAM, 16GB RAM)** với workflow SD 1.5 (Img2Img + ControlNet Canny/Depth/MLSD), đồng thời hỗ trợ chuyển linh hoạt sang **ComfyUI server từ xa** (LAN / Colab / Kaggle / RunPod) cho SDXL / FLUX.
- Cung cấp sẵn preset kiến trúc (Ngoại thất hiện đại, Nội thất tối giản, Indochine, Biệt thự nhiệt đới, Giờ vàng/Ban đêm...), so sánh Trước/Sau trực quan và lưu ảnh PNG chất lượng cao.

## Lộ trình phát triển
- [x] Bước 1: Khởi tạo repository GitHub & cấu trúc dự án
- [ ] Bước 2: Xây khung Extension chuẩn SketchUp 2022 (`su_ai_render.rb`, toolbar, menu, settings, viewport exporter)
- [ ] Bước 3: Xây dựng ComfyUI HTTP Client (pure Ruby) & các bộ Workflow tối ưu cho GTX 1650 Ti / Remote GPU
- [ ] Bước 4: Xây dựng giao diện `UI::HtmlDialog` (Studio UI, Before/After slider, Presets, History)
- [ ] Bước 5: Script đóng gói `.rbz`, cài tự động vào SketchUp 2022 & tài liệu tối ưu ComfyUI cho GTX 1650 Ti
- [ ] Bước 6: Kiểm thử trên SketchUp 2022 Pro & phát hành bản hoàn chỉnh
