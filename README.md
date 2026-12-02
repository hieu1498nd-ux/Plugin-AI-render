# Plugin AI Render Studio for SketchUp 2022 Pro (ComfyUI)

Plugin render kiến trúc bằng AI **hoàn toàn miễn phí, mã nguồn mở (0 Credit)** dành cho **SketchUp 2022 Pro**, kết nối trực tiếp tới **ComfyUI** qua REST API bằng Ruby thuần (không cần cài gem hay thư viện phụ).

## Tính năng chính
- **Tích hợp trực tiếp SketchUp 2022 Pro**: Menu `Extensions → AI Render Studio (ComfyUI)` và thanh Toolbar riêng.
- **Chụp Viewport tự động**: Xuất trực tiếp góc nhìn hiện tại từ SketchUp 2022, tự động làm tròn kích thước bội số 64 và khớp tỷ lệ viewport.
- **Tối ưu sẵn cho GTX 1650 Ti (4GB VRAM, 16GB RAM)**:
  - Profile `SD 1.5 Nhanh` (chạy được ngay trên mọi bản ComfyUI gốc, **0 custom node**).
  - Profile `SD 1.5 + ControlNet Canny` (dùng node `Canny` tích hợp sẵn trong ComfyUI giúp giữ chuẩn đường nét kiến trúc).
  - Profile `SDXL / Remote GPU` & `Custom ComfyUI API Workflow JSON` (hỗ trợ FLUX, LoRA, Upscale khi nối tới GPU mạnh hoặc server từ xa).
- **9 Preset Kiến trúc Việt Nam & Quốc tế**: Ngoại thất hiện đại, Biệt thự giờ vàng, Ban đêm đèn LED, Nội thất tối giản, **Nội thất Indochine**, Bắc Âu, Resort nhiệt đới, **Nhà phố Việt Nam**, Mô hình Clay/Maquette.
- **Studio UI trực quan (`UI::HtmlDialog`)**: Thanh trượt so sánh Trước / Sau (Before/After), theo dõi tiến độ không treo SketchUp, nút Hủy (`/interrupt`), lịch sử render cục bộ, lưu PNG tùy chọn.

## Cấu trúc dự án
```text
Plugin-AI-render/
├── src/
│   ├── su_ai_render.rb                 # Extension loader cho SketchUp 2022
│   └── su_ai_render/
│       ├── main.rb                     # Controller chính, menu, toolbar, worker bất đồng bộ
│       ├── config.rb                   # Lưu/đọc cấu hình SketchUp defaults
│       ├── viewport_capture.rb         # Chụp viewport SketchUp an toàn tỷ lệ & bội số 64
│       ├── comfy_client.rb             # ComfyUI REST API client (pure Ruby Net::HTTP)
│       ├── workflow_builder.rb         # Bộ dựng workflow SD1.5 / ControlNet / SDXL / Custom JSON
│       ├── presets.rb                  # 9 bộ preset kiến trúc
│       ├── history_manager.rb          # Lưu lịch sử render cục bộ
│       ├── assets/icon.svg             # Icon vector cho thanh công cụ SketchUp
│       └── ui/                         # Giao diện HtmlDialog (index.html, styles.css, app.js)
├── workflows/                          # File ComfyUI API JSON mẫu
├── scripts/
│   ├── build_rbz.ps1                   # Đóng gói file .rbz cài qua Extension Manager
│   ├── install_sketchup_2022.ps1       # Cài trực tiếp vào SketchUp 2022 Plugins
│   └── run_comfyui_gtx1650ti.bat       # Khởi chạy ComfyUI tối ưu GTX 1650 Ti 4GB VRAM
└── docs/
    └── GTX_1650TI_SETUP.md             # Hướng dẫn cài ComfyUI & model cho GTX 1650 Ti
```

## Cài đặt vào SketchUp 2022 Pro

### Cách 1: Cài tự động bằng PowerShell (Khuyên dùng)
```powershell
.\scripts\install_sketchup_2022.ps1
```
Sau đó mở lại **SketchUp 2022 Pro** → `Extensions` → `AI Render Studio (ComfyUI)`.

### Cách 2: Đóng gói và cài bằng file `.rbz`
```powershell
.\scripts\build_rbz.ps1
```
Trong SketchUp 2022 Pro: `Extensions` → `Extension Manager` → `Install Extension...` → chọn file `dist\SU_AI_Render_v1.0.0.rbz`.

## Cấu hình ComfyUI cho GTX 1650 Ti (4GB VRAM)
Xem hướng dẫn chi tiết tại [docs/GTX_1650TI_SETUP.md](docs/GTX_1650TI_SETUP.md).

## Lộ trình phát triển
- [x] Bước 1: Khởi tạo repository GitHub & cấu trúc dự án
- [x] Bước 2: Xây khung Extension chuẩn SketchUp 2022 (`su_ai_render.rb`, toolbar, menu, settings, viewport exporter)
- [x] Bước 3: Xây dựng ComfyUI HTTP Client (pure Ruby) & các bộ Workflow tối ưu cho GTX 1650 Ti / Remote GPU
- [x] Bước 4: Xây dựng giao diện `UI::HtmlDialog` (Studio UI, Before/After slider, Presets, History)
- [x] Bước 5: Script đóng gói `.rbz`, cài tự động vào SketchUp 2022 & tài liệu tối ưu ComfyUI cho GTX 1650 Ti
- [x] Bước 6: Kiểm thử trên SketchUp 2022 Pro & phát hành bản hoàn chỉnh
