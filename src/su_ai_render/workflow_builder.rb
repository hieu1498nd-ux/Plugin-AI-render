# frozen_string_literal: true

require 'json'

module SUAiRender
  # Builds ComfyUI API prompt graphs tailored for GTX 1650 Ti (4GB VRAM) and Remote High-VRAM GPUs.
  module WorkflowBuilder
    PROFILES = [
      {
        'id' => 'sd15_gtx1650ti_fast',
        'name' => 'SD 1.5 Nhanh - GTX 1650 Ti 4GB (Khong can Custom Node)',
        'description' => 'Img2Img chuan voi moi ban ComfyUI. Khong can tai them ControlNet, chay muot tren 4GB VRAM (512-768px).'
      },
      {
        'id' => 'sd15_gtx1650ti_controlnet',
        'name' => 'SD 1.5 + ControlNet Canny - GTX 1650 Ti 4GB (Giu hinh khoi)',
        'description' => 'Dung node Canny tich hop san cua ComfyUI + model ControlNet SD1.5 de giu chuan duong net kien truc SketchUp.'
      },
      {
        'id' => 'sdxl_remote_hq',
        'name' => 'SDXL Chat luong cao - GPU 8GB+ / Remote Server',
        'description' => 'Render do phan giai cao 1024px+ voi SDXL Checkpoint (ho tro ControlNet tuy chon) khi dung server ComfyUI tu xa.'
      },
      {
        'id' => 'custom_json',
        'name' => 'Custom ComfyUI API Workflow JSON (FLUX / LoRA / Upscale)',
        'description' => 'Dan truc tiep workflow xuat bang Save (API Format) tu ComfyUI; plugin tu dong gan anh SketchUp va prompt.'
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

    # Pure core-node Img2Img workflow (Zero custom nodes required).
    def build_img2img_fast(settings, image_name, seed)
      checkpoint = require_checkpoint!(settings)
      width  = clamp_int(settings['width'], 256, 2048, 768)
      height = clamp_int(settings['height'], 256, 2048, 512)

      {
        '1' => {
          'class_type' => 'CheckpointLoaderSimple',
          'inputs' => {
            'ckpt_name' => checkpoint
          }
        },
        '2' => {
          'class_type' => 'LoadImage',
          'inputs' => {
            'image' => image_name,
            'upload' => 'image'
          }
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
        '4' => {
          'class_type' => 'VAEEncode',
          'inputs' => {
            'pixels' => ['3', 0],
            'vae' => ['1', 2]
          }
        },
        '5' => {
          'class_type' => 'CLIPTextEncode',
          'inputs' => {
            'text' => settings['prompt'].to_s,
            'clip' => ['1', 1]
          }
        },
        '6' => {
          'class_type' => 'CLIPTextEncode',
          'inputs' => {
            'text' => settings['negative_prompt'].to_s,
            'clip' => ['1', 1]
          }
        },
        '7' => {
          'class_type' => 'KSampler',
          'inputs' => {
            'seed' => seed,
            'steps' => clamp_int(settings['steps'], 1, 80, 22),
            'cfg' => clamp_float(settings['cfg'], 1.0, 20.0, 7.0),
            'sampler_name' => non_empty(settings['sampler_name'], 'dpmpp_2m'),
            'scheduler' => non_empty(settings['scheduler'], 'karras'),
            'denoise' => clamp_float(settings['denoise'], 0.05, 1.0, 0.65),
            'model' => ['1', 0],
            'positive' => ['5', 0],
            'negative' => ['6', 0],
            'latent_image' => ['4', 0]
          }
        },
        '8' => {
          'class_type' => 'VAEDecode',
          'inputs' => {
            'samples' => ['7', 0],
            'vae' => ['1', 2]
          }
        },
        '9' => {
          'class_type' => 'SaveImage',
          'inputs' => {
            'filename_prefix' => 'SUAiRender',
            'images' => ['8', 0]
          }
        }
      }
    end

    # Img2Img + ControlNet workflow using ComfyUI built-in Canny (or optional preprocessors).
    def build_img2img_controlnet(settings, image_name, seed)
      checkpoint = require_checkpoint!(settings)
      cn_model = settings['controlnet_model'].to_s.strip
      if cn_model.empty?
        raise 'Chua chon model ControlNet. Hay tai control_v11p_sd15_canny.pth vao ComfyUI/models/controlnet hoac chuyen sang profile SD 1.5 Nhanh.'
      end

      width  = clamp_int(settings['width'], 256, 2048, 768)
      height = clamp_int(settings['height'], 256, 2048, 512)
      cn_type = settings['controlnet_type'].to_s.strip.downcase
      cn_strength = clamp_float(settings['controlnet_strength'], 0.0, 2.0, 0.75)
      cn_end = clamp_float(settings['controlnet_end'], 0.1, 1.0, 0.85)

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
        '4' => {
          'class_type' => 'VAEEncode',
          'inputs' => { 'pixels' => ['3', 0], 'vae' => ['1', 2] }
        },
        '5' => {
          'class_type' => 'CLIPTextEncode',
          'inputs' => { 'text' => settings['prompt'].to_s, 'clip' => ['1', 1] }
        },
        '6' => {
          'class_type' => 'CLIPTextEncode',
          'inputs' => { 'text' => settings['negative_prompt'].to_s, 'clip' => ['1', 1] }
        },
        '10' => {
          'class_type' => 'ControlNetLoader',
          'inputs' => { 'control_net_name' => cn_model }
        }
      }

      control_image_ref = case cn_type
                          when 'raw'
                            ['3', 0]
                          when 'depth'
                            graph['11'] = {
                              'class_type' => 'DepthAnythingPreprocessor',
                              'inputs' => {
                                'image' => ['3', 0],
                                'ckpt_name' => 'depth_anything_vitb14.pth',
                                'resolution' => [width, height].max
                              }
                            }
                            ['11', 0]
                          when 'mlsd'
                            graph['11'] = {
                              'class_type' => 'M-LSDPreprocessor',
                              'inputs' => {
                                'image' => ['3', 0],
                                'score_threshold' => 0.1,
                                'dist_threshold' => 0.1,
                                'resolution' => [width, height].max
                              }
                            }
                            ['11', 0]
                          else
                            # Default: ComfyUI core built-in Canny node (zero custom nodes required!)
                            graph['11'] = {
                              'class_type' => 'Canny',
                              'inputs' => {
                                'image' => ['3', 0],
                                'low_threshold' => 0.18,
                                'high_threshold' => 0.48
                              }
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
          'cfg' => clamp_float(settings['cfg'], 1.0, 20.0, 7.0),
          'sampler_name' => non_empty(settings['sampler_name'], 'dpmpp_2m'),
          'scheduler' => non_empty(settings['scheduler'], 'karras'),
          'denoise' => clamp_float(settings['denoise'], 0.05, 1.0, 0.72),
          'model' => ['1', 0],
          'positive' => ['12', 0],
          'negative' => ['12', 1],
          'latent_image' => ['4', 0]
        }
      }

      graph['8'] = {
        'class_type' => 'VAEDecode',
        'inputs' => { 'samples' => ['7', 0], 'vae' => ['1', 2] }
      }

      graph['9'] = {
        'class_type' => 'SaveImage',
        'inputs' => { 'filename_prefix' => 'SUAiRender', 'images' => ['8', 0] }
      }

      graph
    end

    # Injects uploaded viewport image, prompts, and seed into a user-supplied ComfyUI API JSON.
    def build_custom_workflow(settings, image_name, seed)
      raw_json = settings['custom_workflow_json'].to_s.strip
      raise 'Chua dan Custom ComfyUI API Workflow JSON.' if raw_json.empty?

      graph = JSON.parse(raw_json)
      unless graph.is_a?(Hash) && !graph.empty?
        raise 'Custom Workflow JSON phai la object dang API Format tu ComfyUI.'
      end

      # 1. Inject LoadImage node
      img_node_id = settings['custom_image_node_id'].to_s.strip
      if img_node_id.empty?
        found_img = graph.find { |_id, node| node.is_a?(Hash) && node['class_type'] == 'LoadImage' }
        img_node_id = found_img ? found_img.first : ''
      end
      if !img_node_id.empty? && graph[img_node_id].is_a?(Hash) && graph[img_node_id]['inputs'].is_a?(Hash)
        graph[img_node_id]['inputs']['image'] = image_name
      end

      # 2. Inject Positive & Negative Prompt nodes (if specified or auto-detected via KSampler)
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
      raise "Custom Workflow JSON khong hop le: #{e.message}"
    end

    def require_checkpoint!(settings)
      ckpt = settings['checkpoint'].to_s.strip
      if ckpt.empty?
        raise 'Chua chon Checkpoint model. Hay bam "Kiem tra ket noi" de tai danh sach model tu ComfyUI.'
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
