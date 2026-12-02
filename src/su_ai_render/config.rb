# frozen_string_literal: true

require 'json'
require 'fileutils'

module SUAiRender
  # Persists user preferences in a UTF-8 JSON file (avoids Windows Registry escaping/size limits in SketchUp).
  module Config
    DEFAULT_SETTINGS = {
      'server_url'            => 'http://127.0.0.1:8188',
      'workflow_profile'      => 'sd15_pro_hd_dual_cn',
      'checkpoint'            => 'Realistic_Vision_V6.0_NV_B1_fp16.safetensors',
      'vae_model'             => 'vae-ft-mse-840000-ema-pruned.safetensors',
      'controlnet_model'      => 'control_v11p_sd15_canny_fp16.safetensors',
      'tile_controlnet_model' => 'control_v11f1e_sd15_tile_fp16.safetensors',
      'controlnet_type'       => 'canny',
      'controlnet_strength'   => 0.42,
      'tile_strength'         => 0.82,
      'controlnet_end'        => 0.88,
      'fidelity_mode'         => 'strict',
      'hires_fix'             => true,
      'hires_scale'           => 1.5,
      'hires_denoise'         => 0.30,
      'clean_capture'         => true,
      'prompt'                => 'photorealistic architectural photography, exact same materials colors furniture signage and layout, realistic global illumination, warm architectural lighting, crisp natural shadows, rich wood grain, realistic metallic sheen and glass reflections, ultra sharp detail, 8k uhd, shot on 24mm full-frame lens',
      'negative_prompt'       => 'cartoon, sketch, black outlines, 3d viewport, wireframe, blurry, distorted text, garbled letters, altered colors, white sheet, tablecloth, plastic texture, low quality, oversaturated, watermark, deformed geometry',
      'preset_id'             => 'photoreal_preserve',
      'width'                 => 768,
      'height'                => 512,
      'match_viewport_ratio'  => true,
      'steps'                 => 24,
      'cfg'                   => 6.2,
      'denoise'               => 0.44,
      'sampler_name'          => 'dpmpp_2m_sde',
      'scheduler'             => 'karras',
      'seed'                  => -1,
      'output_dir'            => '',
      'custom_workflow_json'  => '',
      'custom_image_node_id'  => '',
      'custom_prompt_node_id' => '',
      'custom_neg_node_id'    => ''
    }.freeze

    module_function

    def data_root
      base = if ENV['LOCALAPPDATA'] && !ENV['LOCALAPPDATA'].empty?
               File.join(ENV['LOCALAPPDATA'], 'SUAiRender')
             else
               File.join(Dir.home, '.su_ai_render')
             end
      FileUtils.mkdir_p(base)
      base
    end

    def settings_file
      File.join(data_root, 'settings.json')
    end

    def default_output_dir
      dir = File.join(data_root, 'renders')
      FileUtils.mkdir_p(dir)
      dir
    end

    def temp_dir
      dir = File.join(data_root, 'tmp')
      FileUtils.mkdir_p(dir)
      dir
    end

    def history_file
      File.join(data_root, 'history.json')
    end

    def load
      saved = {}
      path = settings_file
      if File.exist?(path)
        begin
          parsed = JSON.parse(File.read(path, encoding: 'UTF-8'))
          saved = parsed if parsed.is_a?(Hash)
        rescue StandardError
          saved = {}
        end
      end

      merged = DEFAULT_SETTINGS.merge(saved)
      if merged['output_dir'].to_s.strip.empty?
        merged['output_dir'] = default_output_dir
      end
      merged
    end

    def save(settings_hash)
      current = load
      updated = current.merge(stringify_keys(settings_hash))
      FileUtils.mkdir_p(File.dirname(settings_file))
      File.write(settings_file, JSON.pretty_generate(updated), encoding: 'UTF-8')
      updated
    end

    def normalize_server_url(url)
      cleaned = url.to_s.strip
      cleaned = DEFAULT_SETTINGS['server_url'] if cleaned.empty?
      cleaned = "http://#{cleaned}" unless cleaned =~ %r{\Ahttps?://}i
      cleaned.sub(%r{/+\z}, '')
    end

    def stringify_keys(hash)
      out = {}
      hash.each { |k, v| out[k.to_s] = v }
      out
    end
  end
end
