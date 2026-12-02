# frozen_string_literal: true

require 'json'

module SUAiRender
  # Builds ComfyUI API prompt graphs tailored for GTX 1650 Ti (4GB VRAM) and Remote High-VRAM GPUs.
  module WorkflowBuilder
    PROFILES = [
      {
        'id' => 'sd15_pro_hd_dual_cn',
        'name' => 'Chất lượng cao HD — Giữ màu & nét + Tăng nét 1,5× (Khuyên dùng)',
        'description' => 'Giữ chuẩn màu gỗ, chữ, vật liệu và đường nét kiến trúc nhờ kết hợp Tile + Canny + VAE ft-mse + tăng nét 2 lượt (an toàn 4GB VRAM).'
      },
      {
        'id' => 'sd15_gtx1650ti_controlnet',
        'name' => 'Nhanh 1 lượt — Có bám nét kiến trúc (Thử góc nhìn)',
        'description' => 'Kết xuất 1 lượt nhanh với ControlNet đơn, phù hợp khi xoay thử nhiều góc phối cảnh.'
      },
      {
        'id' => 'sd15_gtx1650ti_fast',
        'name' => 'Cơ bản — Không dùng ControlNet',
        'description' => 'Chuyển ảnh cơ bản, chạy được với mọi bản ComfyUI gốc mà không cần thêm mô hình phụ.'
      },
      {
        'id' => 'sdxl_remote_hq',
        'name' => 'Độ phân giải lớn SDXL — Máy chủ GPU 8GB+ / Từ xa',
        'description' => 'Dành cho máy tính có GPU 8GB VRAM trở lên hoặc máy chủ ComfyUI từ xa (1024px+).'
      },
      {
        'id' => 'custom_json',
        'name' => 'Quy trình tùy chỉnh (JSON từ ComfyUI — FLUX / LoRA)',
        'description' => 'Dán tệp quy trình xuất bằng Save (API Format) từ ComfyUI; tiện ích tự gắn ảnh khung nhìn và mô tả.'
      }
    ].freeze

    module_function

    def profiles
      PROFILES
    end

    # Returns [workflow_hash, resolved_seed]
    def build(settings, uploaded_image_name)
      profile = settings['workflow_profile'].to_s
      seed = resolve_seed(settings['seed'])

      case profile
      when 'sd15_pro_hd_dual_cn'
        [build_pro_hd_dual_cn(settings, uploaded_image_name, seed), seed]
      when 'sd15_gtx1650ti_controlnet'
        [build_img2img_controlnet(settings, uploaded_image_name, seed), seed]
      when 'sdxl_remote_hq'
        if !settings['controlnet_model'].to_s.strip.empty?
          [build_img2img_controlnet(settings, uploaded_image_name, seed), seed]
        else
          [build_img2img_fast(settings, uploaded_image_name, seed), seed]
        end
      when 'custom_json'
        [build_custom_workflow(settings, uploaded_image_name, seed), seed]
      else
        [build_img2img_fast(settings, uploaded_image_name, seed), seed]
      end
    end

    def resolve_seed(raw_seed)
      val = raw_seed.to_i
      return val if val >= 0

      rand(1..4_294_967_295)
    end

    # Pro HD Workflow: External VAE + Dual ControlNet (Tile + Canny) + Optional 2-Pass Hires Fix 1.5x (Tiled VAE for 4GB VRAM safety!)
    def build_pro_hd_dual_cn(settings, image_name, seed)
      checkpoint = require_checkpoint!(settings)
      width  = clamp_int(settings['width'], 256, 1536, 768)
      height = clamp_int(settings['height'], 256, 1536, 512)

      vae_name    = settings['vae_model'].to_s.strip
      tile_model  = settings['tile_controlnet_model'].to_s.strip
      canny_model = settings['controlnet_model'].to_s.strip

      tile_strength  = clamp_float(settings['tile_strength'], 0.0, 1.5, 0.82)
      canny_strength = clamp_float(settings['controlnet_strength'], 0.0, 1.5, 0.42)
      cn_end         = clamp_float(settings['controlnet_end'], 0.1, 1.0, 0.88)

      steps   = clamp_int(settings['steps'], 10, 60, 24)
      cfg     = clamp_float(settings['cfg'], 1.0, 15.0, 6.2)
      denoise = clamp_float(settings['denoise'], 0.10, 0.95, 0.44)
      sampler = non_empty(settings['sampler_name'], 'dpmpp_2m_sde')
      sched   = non_empty(settings['scheduler'], 'karras')

      hires_enabled = settings.key?('hires_fix') ? settings['hires_fix'] : true
      hires_scale   = clamp_float(settings['hires_scale'], 1.1, 2.0, 1.5)
      hires_denoise = clamp_float(settings['hires_denoise'], 0.15, 0.55, 0.30)

      graph = {
        '1' => {
          'class_type' => 'CheckpointLoaderSimple',
          'inputs' => { 'ckpt_name' => checkpoint }
        },
        '2' => {
          'class_type' => 'LoadImage',
          'inputs' => { 'image' => image_name, 'upload' => 'image' }
        },
        '3' => {
          'class_type' => 'ImageScale',
          'inputs' => {
            'image' => ['2', 0],
            'upscale_method' => 'lanczos',
            'width' => width,
            'height' => height,
            'crop' => 'disabled'
          }
        },
        '5' => {
          'class_type' => 'CLIPTextEncode',
          'inputs' => { 'text' => settings['prompt'].to_s, 'clip' => ['1', 1] }
        },
        '6' => {
          'class_type' => 'CLIPTextEncode',
          'inputs' => { 'text' => settings['negative_prompt'].to_s, 'clip' => ['1', 1] }
        }
      }

      # Use external quality VAE (vae-ft-mse-840000) if available; else checkpoint VAE.
      vae_ref = ['1', 2]
      if !vae_name.empty? && vae_name != 'pixel_space'
        graph['20'] = {
          'class_type' => 'VAELoader',
          'inputs' => { 'vae_name' => vae_name }
        }
        vae_ref = ['20', 0]
      end

      graph['4'] = {
        'class_type' => 'VAEEncodeTiled',
        'inputs' => {
          'pixels' => ['3', 0],
          'vae' => vae_ref,
          'tile_size' => 512,
          'overlap' => 64,
          'temporal_size' => 64,
          'temporal_overlap' => 8
        }
      }

      pos_ref = ['5', 0]
      neg_ref = ['6', 0]

      # ControlNet #1: TILE (preserves exact colors, wood tone, Vietnamese text, statues, lighting layout)
      if !tile_model.empty? && tile_strength > 0.01
        graph['10'] = {
          'class_type' => 'ControlNetLoader',
          'inputs' => { 'control_net_name' => tile_model }
        }
        graph['12'] = {
          'class_type' => 'ControlNetApplyAdvanced',
          'inputs' => {
            'positive' => pos_ref,
            'negative' => neg_ref,
            'control_net' => ['10', 0],
            'image' => ['3', 0],
            'strength' => tile_strength,
            'start_percent' => 0.0,
            'end_percent' => cn_end
          }
        }
        pos_ref = ['12', 0]
        neg_ref = ['12', 1]
      end

      # ControlNet #2: CANNY (locks straight architectural edges cleanly without overpowering textures)
      if !canny_model.empty? && canny_strength > 0.01
        graph['13'] = {
          'class_type' => 'ControlNetLoader',
          'inputs' => { 'control_net_name' => canny_model }
        }
        graph['14'] = {
          'class_type' => 'Canny',
          'inputs' => {
            'image' => ['3', 0],
            'low_threshold' => 0.22,
            'high_threshold' => 0.55
          }
        }
        graph['15'] = {
          'class_type' => 'ControlNetApplyAdvanced',
          'inputs' => {
            'positive' => pos_ref,
            'negative' => neg_ref,
            'control_net' => ['13', 0],
            'image' => ['14', 0],
            'strength' => canny_strength,
            'start_percent' => 0.0,
            'end_percent' => [cn_end, 0.80].min
          }
        }
        pos_ref = ['15', 0]
        neg_ref = ['15', 1]
      end

      # Pass 1 KSampler
      graph['7'] = {
        'class_type' => 'KSampler',
        'inputs' => {
          'seed' => seed,
          'steps' => steps,
          'cfg' => cfg,
          'sampler_name' => sampler,
          'scheduler' => sched,
          'denoise' => denoise,
          'model' => ['1', 0],
          'positive' => pos_ref,
          'negative' => neg_ref,
          'latent_image' => ['4', 0]
        }
      }

      graph['8'] = {
        'class_type' => 'VAEDecodeTiled',
        'inputs' => {
          'samples' => ['7', 0],
          'vae' => vae_ref,
          'tile_size' => 512,
          'overlap' => 64,
          'temporal_size' => 64,
          'temporal_overlap' => 8
        }
      }

      final_img_ref = ['8', 0]

      # Pass 2: Hires Fix 1.5x Detailer (uses tiled VAE so GTX 1650 Ti 4GB never OOMs)
      if hires_enabled
        graph['30'] = {
          'class_type' => 'ImageScaleBy',
          'inputs' => {
            'image' => ['8', 0],
            'upscale_method' => 'lanczos',
            'scale_by' => hires_scale
          }
        }
        graph['31'] = {
          'class_type' => 'VAEEncodeTiled',
          'inputs' => {
            'pixels' => ['30', 0],
            'vae' => vae_ref,
            'tile_size' => 512,
            'overlap' => 64,
            'temporal_size' => 64,
            'temporal_overlap' => 8
          }
        }

        hr_pos = ['5', 0]
        hr_neg = ['6', 0]
        # Re-apply Tile ControlNet at HD scale on original crisp viewport upscaled to 1.5x to sharpen fine details/lettering!
        if !tile_model.empty? && tile_strength > 0.01
          graph['32'] = {
            'class_type' => 'ImageScaleBy',
            'inputs' => {
              'image' => ['3', 0],
              'upscale_method' => 'lanczos',
              'scale_by' => hires_scale
            }
          }
          graph['33'] = {
            'class_type' => 'ControlNetApplyAdvanced',
            'inputs' => {
              'positive' => hr_pos,
              'negative' => hr_neg,
              'control_net' => ['10', 0],
              'image' => ['32', 0],
              'strength' => [tile_strength * 0.9, 0.95].min.round(2),
              'start_percent' => 0.0,
              'end_percent' => 0.85
            }
          }
          hr_pos = ['33', 0]
          hr_neg = ['33', 1]
        end

        graph['35'] = {
          'class_type' => 'KSampler',
          'inputs' => {
            'seed' => seed + 1,
            'steps' => 14,
            'cfg' => [cfg, 6.0].min,
            'sampler_name' => sampler,
            'scheduler' => sched,
            'denoise' => hires_denoise,
            'model' => ['1', 0],
            'positive' => hr_pos,
            'negative' => hr_neg,
            'latent_image' => ['31', 0]
          }
        }
        graph['36'] = {
          'class_type' => 'VAEDecodeTiled',
          'inputs' => {
            'samples' => ['35', 0],
            'vae' => vae_ref,
            'tile_size' => 512,
            'overlap' => 64,
            'temporal_size' => 64,
            'temporal_overlap' => 8
          }
        }
        final_img_ref = ['36', 0]
      end

      graph['9'] = {
        'class_type' => 'SaveImage',
        'inputs' => {
          'filename_prefix' => 'SUAiRender_HD',
          'images' => final_img_ref
        }
      }

      graph
    end

    # Pure core-node Img2Img workflow (Zero custom nodes required).
    def build_img2img_fast(settings, image_name, seed)
      checkpoint = require_checkpoint!(settings)
      width  = clamp_int(settings['width'], 256, 2048, 768)
      height = clamp_int(settings['height'], 256, 2048, 512)
      vae_name = settings['vae_model'].to_s.strip

      graph = {
        '1' => {
          'class_type' => 'CheckpointLoaderSimple',
          'inputs' => { 'ckpt_name' => checkpoint }
        },
        '2' => {
          'class_type' => 'LoadImage',
          'inputs' => { 'image' => image_name, 'upload' => 'image' }
        },
        '3' => {
          'class_type' => 'ImageScale',
          'inputs' => {
            'image' => ['2', 0],
            'upscale_method' => 'lanczos',
            'width' => width,
            'height' => height,
            'crop' => 'disabled'
          }
        },
        '5' => {
          'class_type' => 'CLIPTextEncode',
          'inputs' => { 'text' => settings['prompt'].to_s, 'clip' => ['1', 1] }
        },
        '6' => {
          'class_type' => 'CLIPTextEncode',
          'inputs' => { 'text' => settings['negative_prompt'].to_s, 'clip' => ['1', 1] }
        }
      }

      vae_ref = ['1', 2]
      if !vae_name.empty? && vae_name != 'pixel_space'
        graph['20'] = { 'class_type' => 'VAELoader', 'inputs' => { 'vae_name' => vae_name } }
        vae_ref = ['20', 0]
      end

      graph['4'] = { 'class_type' => 'VAEEncode', 'inputs' => { 'pixels' => ['3', 0], 'vae' => vae_ref } }
      graph['7'] = {
        'class_type' => 'KSampler',
        'inputs' => {
          'seed' => seed,
          'steps' => clamp_int(settings['steps'], 1, 80, 22),
          'cfg' => clamp_float(settings['cfg'], 1.0, 20.0, 6.5),
          'sampler_name' => non_empty(settings['sampler_name'], 'dpmpp_2m_sde'),
          'scheduler' => non_empty(settings['scheduler'], 'karras'),
          'denoise' => clamp_float(settings['denoise'], 0.05, 1.0, 0.50),
          'model' => ['1', 0],
          'positive' => ['5', 0],
          'negative' => ['6', 0],
          'latent_image' => ['4', 0]
        }
      }
      graph['8'] = { 'class_type' => 'VAEDecode', 'inputs' => { 'samples' => ['7', 0], 'vae' => vae_ref } }
      graph['9'] = { 'class_type' => 'SaveImage', 'inputs' => { 'filename_prefix' => 'SUAiRender', 'images' => ['8', 0] } }
      graph
    end

    # Single ControlNet workflow (fast 1-pass).
    def build_img2img_controlnet(settings, image_name, seed)
      checkpoint = require_checkpoint!(settings)
      cn_model = settings['controlnet_model'].to_s.strip
      if cn_model.empty?
        raise 'Chưa chọn mô hình ControlNet. Hãy tải tệp vào thư mục controlnet của ComfyUI hoặc chuyển sang chế độ Cơ bản.'
      end

      width  = clamp_int(settings['width'], 256, 2048, 768)
      height = clamp_int(settings['height'], 256, 2048, 512)
      cn_type = settings['controlnet_type'].to_s.strip.downcase
      cn_strength = clamp_float(settings['controlnet_strength'], 0.0, 2.0, 0.75)
      cn_end = clamp_float(settings['controlnet_end'], 0.1, 1.0, 0.85)
      vae_name = settings['vae_model'].to_s.strip

      graph = {
        '1' => { 'class_type' => 'CheckpointLoaderSimple', 'inputs' => { 'ckpt_name' => checkpoint } },
        '2' => { 'class_type' => 'LoadImage', 'inputs' => { 'image' => image_name, 'upload' => 'image' } },
        '3' => {
          'class_type' => 'ImageScale',
          'inputs' => { 'image' => ['2', 0], 'upscale_method' => 'lanczos', 'width' => width, 'height' => height, 'crop' => 'disabled' }
        },
        '5' => { 'class_type' => 'CLIPTextEncode', 'inputs' => { 'text' => settings['prompt'].to_s, 'clip' => ['1', 1] } },
        '6' => { 'class_type' => 'CLIPTextEncode', 'inputs' => { 'text' => settings['negative_prompt'].to_s, 'clip' => ['1', 1] } },
        '10' => { 'class_type' => 'ControlNetLoader', 'inputs' => { 'control_net_name' => cn_model } }
      }

      vae_ref = ['1', 2]
      if !vae_name.empty? && vae_name != 'pixel_space'
        graph['20'] = { 'class_type' => 'VAELoader', 'inputs' => { 'vae_name' => vae_name } }
        vae_ref = ['20', 0]
      end

      graph['4'] = { 'class_type' => 'VAEEncode', 'inputs' => { 'pixels' => ['3', 0], 'vae' => vae_ref } }

      control_image_ref = case cn_type
                          when 'raw', 'tile'
                            ['3', 0]
                          when 'depth'
                            graph['11'] = {
                              'class_type' => 'DepthAnythingPreprocessor',
                              'inputs' => { 'image' => ['3', 0], 'ckpt_name' => 'depth_anything_vitb14.pth', 'resolution' => [width, height].max }
                            }
                            ['11', 0]
                          when 'mlsd'
                            graph['11'] = {
                              'class_type' => 'M-LSDPreprocessor',
                              'inputs' => { 'image' => ['3', 0], 'score_threshold' => 0.1, 'dist_threshold' => 0.1, 'resolution' => [width, height].max }
                            }
                            ['11', 0]
                          else
                            graph['11'] = {
                              'class_type' => 'Canny',
                              'inputs' => { 'image' => ['3', 0], 'low_threshold' => 0.22, 'high_threshold' => 0.55 }
                            }
                            ['11', 0]
                          end

      graph['12'] = {
        'class_type' => 'ControlNetApplyAdvanced',
        'inputs' => {
          'positive' => ['5', 0],
          'negative' => ['6', 0],
          'control_net' => ['10', 0],
          'image' => control_image_ref,
          'strength' => cn_strength,
          'start_percent' => 0.0,
          'end_percent' => cn_end
        }
      }

      graph['7'] = {
        'class_type' => 'KSampler',
        'inputs' => {
          'seed' => seed,
          'steps' => clamp_int(settings['steps'], 1, 80, 22),
          'cfg' => clamp_float(settings['cfg'], 1.0, 20.0, 6.5),
          'sampler_name' => non_empty(settings['sampler_name'], 'dpmpp_2m_sde'),
          'scheduler' => non_empty(settings['scheduler'], 'karras'),
          'denoise' => clamp_float(settings['denoise'], 0.05, 1.0, 0.55),
          'model' => ['1', 0],
          'positive' => ['12', 0],
          'negative' => ['12', 1],
          'latent_image' => ['4', 0]
        }
      }

      graph['8'] = { 'class_type' => 'VAEDecode', 'inputs' => { 'samples' => ['7', 0], 'vae' => vae_ref } }
      graph['9'] = { 'class_type' => 'SaveImage', 'inputs' => { 'filename_prefix' => 'SUAiRender', 'images' => ['8', 0] } }
      graph
    end

    def build_custom_workflow(settings, image_name, seed)
      raw_json = settings['custom_workflow_json'].to_s.strip
      raise 'Chưa dán nội dung quy trình JSON tùy chỉnh từ ComfyUI.' if raw_json.empty?

      graph = JSON.parse(raw_json)
      unless graph.is_a?(Hash) && !graph.empty?
        raise 'Tệp quy trình JSON phải đúng định dạng API Format xuất từ ComfyUI.'
      end

      img_node_id = settings['custom_image_node_id'].to_s.strip
      if img_node_id.empty?
        found_img = graph.find { |_id, node| node.is_a?(Hash) && node['class_type'] == 'LoadImage' }
        img_node_id = found_img ? found_img.first : ''
      end
      if !img_node_id.empty? && graph[img_node_id].is_a?(Hash) && graph[img_node_id]['inputs'].is_a?(Hash)
        graph[img_node_id]['inputs']['image'] = image_name
      end

      pos_node_id = settings['custom_prompt_node_id'].to_s.strip
      neg_node_id = settings['custom_neg_node_id'].to_s.strip

      ksampler = graph.find { |_id, node| node.is_a?(Hash) && node['class_type'].to_s.include?('KSampler') }
      if ksampler
        ks_inputs = ksampler[1]['inputs'] || {}
        ks_inputs['seed'] = seed if ks_inputs.key?('seed')
        if pos_node_id.empty? && ks_inputs['positive'].is_a?(Array)
          candidate = ks_inputs['positive'].first.to_s
          pos_node_id = candidate if graph.dig(candidate, 'class_type') == 'CLIPTextEncode'
        end
        if neg_node_id.empty? && ks_inputs['negative'].is_a?(Array)
          candidate = ks_inputs['negative'].first.to_s
          neg_node_id = candidate if graph.dig(candidate, 'class_type') == 'CLIPTextEncode'
        end
      end

      if !pos_node_id.empty? && graph.dig(pos_node_id, 'inputs')&.key?('text')
        graph[pos_node_id]['inputs']['text'] = settings['prompt'].to_s
      end
      if !neg_node_id.empty? && graph.dig(neg_node_id, 'inputs')&.key?('text')
        graph[neg_node_id]['inputs']['text'] = settings['negative_prompt'].to_s
      end

      graph
    rescue JSON::ParserError => e
      raise "Nội dung JSON tùy chỉnh không hợp lệ: #{e.message}"
    end

    def require_checkpoint!(settings)
      ckpt = settings['checkpoint'].to_s.strip
      if ckpt.empty?
        raise 'Chưa chọn mô hình chính (Checkpoint). Hãy mở mục Máy chủ & Mô hình và bấm Kết nối.'
      end
      ckpt
    end

    def clamp_int(val, min_v, max_v, fallback)
      n = val.nil? || val.to_s.strip.empty? ? fallback : val.to_i
      n = min_v if n < min_v
      n = max_v if n > max_v
      n
    end

    def clamp_float(val, min_v, max_v, fallback)
      n = val.nil? || val.to_s.strip.empty? ? fallback : val.to_f
      n = min_v if n < min_v
      n = max_v if n > max_v
      n
    end

    def non_empty(val, fallback)
      s = val.to_s.strip
      s.empty? ? fallback : s
    end
  end
end
