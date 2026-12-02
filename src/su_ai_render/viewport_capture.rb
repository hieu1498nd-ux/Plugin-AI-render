# frozen_string_literal: true

require 'base64'
require 'fileutils'
require 'time'

module SUAiRender
  # Captures the active SketchUp 2022 viewport cleanly at SD-friendly dimensions.
  module ViewportCapture
    module_function

    # Rounds a dimension to the nearest multiple of 64 (min 256, max 2048).
    def snap_dimension(value, step = 64, min_val = 256, max_val = 2048)
      v = value.to_i
      v = min_val if v < min_val
      v = max_val if v > max_val
      snapped = ((v.to_f / step).round * step).to_i
      snapped = min_val if snapped < min_val
      snapped = max_val if snapped > max_val
      snapped
    end

    # Computes target width & height based on user settings and active viewport ratio.
    def compute_dimensions(view, requested_width, requested_height, match_ratio)
      base_w = snap_dimension(requested_width)
      base_h = snap_dimension(requested_height)
      return [base_w, base_h] unless match_ratio

      vp_w = view.vpwidth.to_f
      vp_h = view.vpheight.to_f
      return [base_w, base_h] if vp_w <= 0 || vp_h <= 0

      ratio = vp_w / vp_h
      # Keep total pixel budget close to requested_width * requested_height so 4GB VRAM stays safe.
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

    # Exports active SketchUp viewport to a PNG file and returns metadata + base64 preview.
    def capture(options = {})
      model = Sketchup.active_model
      raise 'Khong tim thay model SketchUp dang mo.' unless model

      view = model.active_view
      raise 'Khong tim thay viewport SketchUp.' unless view

      req_w = (options['width'] || options[:width] || 768).to_i
      req_h = (options['height'] || options[:height] || 512).to_i
      match_ratio = options.key?('match_viewport_ratio') ? options['match_viewport_ratio'] : true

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

      ok = view.write_image(write_opts)
      unless ok && File.exist?(filepath) && File.size(filepath) > 0
        raise 'Khong the xuat anh tu viewport SketchUp.'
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
        'data_url' => data_url,
        'captured_at' => Time.now.iso8601
      }
    end
  end
end
