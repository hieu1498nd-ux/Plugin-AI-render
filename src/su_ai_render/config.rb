# frozen_string_literal: true

require 'json'
require 'fileutils'

module SUAiRender
  # Persists user preferences in SketchUp defaults and manages local storage paths.
  module Config
    PREF_SECTION = 'SUAiRender_v1'
    PREF_KEY     = 'settings_json'

    DEFAULT_SETTINGS = {
      'server_url'            => 'http://127.0.0.1:8188',
      'workflow_profile'      => 'sd15_gtx1650ti_fast',
      'checkpoint'            => '',
      'controlnet_model'      => '',
      'controlnet_type'       => 'canny',
      'controlnet_strength'   => 0.72,
      'controlnet_end'        => 0.85,
      'prompt'                => 'photorealistic architectural photography, modern villa, natural daylight, realistic concrete glass and warm wood materials, lush landscaping, sharp focus, 8k uhd, architectural digest',
      'negative_prompt'       => 'cartoon, sketch, anime, 3d render, plastic, blurry, low quality, distorted geometry, crooked lines, watermark, text, oversaturated, bad anatomy',
      'preset_id'             => 'modern_exterior',
      'width'                 => 768,
      'height'                => 512,
      'match_viewport_ratio'  => true,
      'steps'                 => 22,
      'cfg'                   => 7.0,
      'denoise'               => 0.65,
      'sampler_name'          => 'dpmpp_2m',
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
      raw = Sketchup.read_default(PREF_SECTION, PREF_KEY, nil)
      saved = {}
      if raw.is_a?(String) && !raw.empty?
        begin
          parsed = JSON.parse(raw)
          saved = parsed if parsed.is_a?(Hash)
        rescue JSON::ParserError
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
      Sketchup.write_default(PREF_SECTION, PREF_KEY, JSON.generate(updated))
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
