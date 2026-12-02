# frozen_string_literal: true

require 'fileutils'

module SUAiRender
  # Auto-detects local ComfyUI Desktop v2 or Portable installs and launches them with GTX 1650 Ti safe flags.
  module ComfyLauncher
    module_function

    # Returns { 'type' => ..., 'python' => ..., 'main_py' => ..., 'workdir' => ..., 'shared_dir' => ... } or nil
    def detect_installation
      local_app = ENV['LOCALAPPDATA'].to_s
      user_home = ENV['USERPROFILE'] || Dir.home

      # 1. ComfyUI Desktop v2 (%LOCALAPPDATA%\Comfy-Desktop\ComfyUI-Installs\ComfyUI)
      if !local_app.empty?
        desktop_root = File.join(local_app, 'Comfy-Desktop', 'ComfyUI-Installs', 'ComfyUI', 'ComfyUI')
        desktop_py   = File.join(desktop_root, '.venv', 'Scripts', 'python.exe')
        desktop_main = File.join(desktop_root, 'main.py')
        shared_dir   = File.join(local_app, 'Comfy-Desktop', 'ComfyUI-Shared')
        if File.exist?(desktop_py) && File.exist?(desktop_main)
          return {
            'type' => 'ComfyUI Desktop v2',
            'python' => desktop_py,
            'main_py' => desktop_main,
            'workdir' => desktop_root,
            'shared_dir' => File.directory?(shared_dir) ? shared_dir : nil
          }
        end
      end

      # 2. ComfyUI Portable in common directories
      portable_candidates = [
        'C:/ComfyUI_windows_portable',
        'D:/ComfyUI_windows_portable',
        'E:/ComfyUI_windows_portable',
        File.join(user_home, 'ComfyUI_windows_portable'),
        File.join(user_home, 'Desktop', 'ComfyUI_windows_portable'),
        File.join(user_home, 'Downloads', 'ComfyUI_windows_portable')
      ]

      portable_candidates.each do |root|
        py = File.join(root, 'python_embeded', 'python.exe')
        main_py = File.join(root, 'ComfyUI', 'main.py')
        if File.exist?(py) && File.exist?(main_py)
          return {
            'type' => 'ComfyUI Portable',
            'python' => py,
            'main_py' => main_py,
            'workdir' => root,
            'shared_dir' => nil
          }
        end
      end

      nil
    end

    # Writes a lightweight extra_model_paths yaml so ComfyUI Desktop Shared models are always loaded.
    def ensure_shared_paths_config(shared_dir)
      return nil unless shared_dir && File.directory?(shared_dir)

      yaml_path = File.join(Config.data_root, 'comfy_shared_paths.yaml')
      normalized = shared_dir.tr('\\', '/')
      content = <<~YAML
        comfyui_desktop_shared:
          base_path: "#{normalized}"
          is_default: true
          checkpoints: models/checkpoints/
          controlnet: |
            models/controlnet/
            models/t2i_adapter/
          loras: models/loras/
          vae: models/vae/
          upscale_models: models/upscale_models/
          clip: models/clip/
          clip_vision: models/clip_vision/
          embeddings: models/embeddings/
          diffusion_models: |
            models/diffusion_models/
            models/unet/
          text_encoders: models/text_encoders/
      YAML
      File.write(yaml_path, content, encoding: 'UTF-8')
      yaml_path
    end

    # Launches local ComfyUI in a detached console window on port 8188 with GTX 1650 Ti flags.
    def launch!(port: 8188)
      install = detect_installation
      unless install
        raise 'Không tìm thấy ComfyUI trên máy. Hãy cài đặt ComfyUI Desktop hoặc ComfyUI Portable (xem docs/GTX_1650TI_SETUP.md).'
      end

      py_win   = install['python'].tr('/', '\\')
      main_win = install['main_py'].tr('/', '\\')
      work_win = install['workdir'].tr('/', '\\')

      extra_args = [
        '--lowvram',
        '--fp32-vae',
        '--preview-method none',
        '--listen 127.0.0.1',
        "--port #{port.to_i}"
      ]

      if install['shared_dir']
        yaml_cfg = ensure_shared_paths_config(install['shared_dir'])
        extra_args << "--extra-model-paths-config \"#{yaml_cfg.tr('/', '\\')}\"" if yaml_cfg
        out_dir = File.join(install['shared_dir'], 'output').tr('/', '\\')
        in_dir  = File.join(install['shared_dir'], 'input').tr('/', '\\')
        extra_args << "--output-directory \"#{out_dir}\"" if File.directory?(out_dir)
        extra_args << "--input-directory \"#{in_dir}\"" if File.directory?(in_dir)
      end

      # Generate a helper launcher bat in %LOCALAPPDATA%\SUAiRender so quoting never breaks on Windows.
      bat_path = File.join(Config.data_root, 'launch_comfyui_su.bat').tr('/', '\\')
      bat_content = <<~BAT
        @echo off
        title ComfyUI Server (SketchUp AI Render - Port #{port.to_i})
        cd /d "#{work_win}"
        "#{py_win}" -s "#{main_win}" #{extra_args.join(' ')}
        if errorlevel 1 (
          echo.
          echo [LOI] ComfyUI dung dot ngot. Kiem tra thong bao loi phia tren!
          pause
        )
      BAT
      File.write(bat_path, bat_content, encoding: 'UTF-8')

      pid = Process.spawn("cmd.exe /c start \"ComfyUI Server\" \"#{bat_path}\"")
      Process.detach(pid)

      {
        'launched' => true,
        'type' => install['type'],
        'port' => port.to_i,
        'server_url' => "http://127.0.0.1:#{port.to_i}",
        'bat_path' => bat_path
      }
    end
  end
end
