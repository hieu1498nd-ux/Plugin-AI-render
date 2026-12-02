# frozen_string_literal: true

require 'base64'
require 'fileutils'
require 'time'

module SUAiRender
  # Captures the active SketchUp 2022 viewport cleanly at SD-friendly dimensions,
  # optionally hiding black edges, profiles, guides, axes, and dimensions during capture.
  module ViewportCapture
    CLEAN_RENDER_OVERRIDES = {
      'EdgeDisplayMode'          => 0,     # Hide black cartoon edges
      'DrawSilhouettes'          => false, # Hide heavy profile outlines
      'HideConstructionGeometry' => true,  # Hide dashed guide lines & guide points
      'DisplayDims'              => false, # Hide dimension labels (e.g. 2840 mm)
      'DisplayText'              => false, # Hide screen/callout text
      'DisplaySketchAxes'        => false, # Hide RGB axes
      'DisplaySectionPlanes'     => false  # Hide gray section planes
    }.freeze

    module_function

    def snap_dimension(value, step = 64, min_val = 256, max_val = 2048)
      v = value.to_i
      v = min_val if v < min_val
      v = max_val if v > max_val
      snapped = ((v.to_f / step).round * step).to_i
      snapped = min_val if snapped < min_val
      snapped = max_val if snapped > max_val
      snapped
    end

    def compute_dimensions(view, requested_width, requested_height, match_ratio)
      base_w = snap_dimension(requested_width)
      base_h = snap_dimension(requested_height)
      return [base_w, base_h] unless match_ratio

      vp_w = view.vpwidth.to_f
      vp_h = view.vpheight.to_f
      return [base_w, base_h] if vp_w <= 0 || vp_h <= 0

      ratio = vp_w / vp_h
      budget = [base_w, base_h].max.to_f
      if ratio >= 1.0
        target_w = snap_dimension(budget)
        target_h = snap_dimension(target_w / ratio)
      else
        target_h = snap_dimension(budget)
        target_w = snap_dimension(target_h * ratio)
      end
      [target_w, target_h]
    end

    def capture(options = {})
      model = Sketchup.active_model
      raise 'Không tìm thấy bản vẽ SketchUp đang mở.' unless model

      view = model.active_view
      raise 'Không tìm thấy khung nhìn SketchUp.' unless view

      req_w = (options['width'] || options[:width] || 768).to_i
      req_h = (options['height'] || options[:height] || 512).to_i
      match_ratio = options.key?('match_viewport_ratio') ? options['match_viewport_ratio'] : true
      clean_capture = options.key?('clean_capture') ? options['clean_capture'] : true

      width, height = compute_dimensions(view, req_w, req_h, match_ratio)

      FileUtils.mkdir_p(Config.temp_dir)
      stamp = Time.now.strftime('%Y%m%d_%H%M%S')
      filename = "su_viewport_#{stamp}.png"
      filepath = File.join(Config.temp_dir, filename)

      write_opts = {
        filename: filepath,
        width: width,
        height: height,
        antialias: true,
        transparent: false
      }

      ok = with_clean_rendering(model, view, clean_capture) do
        view.write_image(write_opts)
      end

      unless ok && File.exist?(filepath) && File.size(filepath) > 0
        raise 'Không thể xuất ảnh từ khung nhìn SketchUp.'
      end

      raw_bytes = File.binread(filepath)
      data_url = "data:image/png;base64,#{Base64.strict_encode64(raw_bytes)}"

      {
        'filepath' => filepath,
        'filename' => filename,
        'width' => width,
        'height' => height,
        'viewport_width' => view.vpwidth,
        'viewport_height' => view.vpheight,
        'clean_capture' => clean_capture,
        'data_url' => data_url,
        'captured_at' => Time.now.iso8601
      }
    end

    def with_clean_rendering(model, view, enabled)
      return yield unless enabled

      ro = model.rendering_options
      saved = {}
      CLEAN_RENDER_OVERRIDES.each do |key, val|
        next unless ro.key?(key)

        saved[key] = ro[key]
        ro[key] = val
      end
      view.refresh
      yield
    ensure
      if saved && !saved.empty?
        saved.each { |key, old_val| ro[key] = old_val }
        view.refresh
      end
    end
  end
end
