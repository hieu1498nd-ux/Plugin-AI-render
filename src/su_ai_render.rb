# frozen_string_literal: true

require 'sketchup.rb'
require 'extensions.rb'

module SUAiRender
  EXTENSION_ID      = 'su_ai_render'
  EXTENSION_NAME    = 'Kết xuất Ảnh AI (ComfyUI)'
  EXTENSION_VERSION = '1.1.0'
  EXTENSION_CREATOR = 'hieu1498nd-ux'

  unless file_loaded?(__FILE__)
    loader_path = File.join(__dir__, 'su_ai_render', 'main')
    ex = SketchupExtension.new(EXTENSION_NAME, loader_path)
    ex.description = 'Tiện ích kết xuất phối cảnh kiến trúc bằng AI miễn phí cho SketchUp 2022 Pro qua ComfyUI (tối ưu sẵn cho GTX 1650 Ti 4GB VRAM và máy chủ từ xa).'
    ex.version     = EXTENSION_VERSION
    ex.copyright   = 'Giấy phép MIT - 2026 hieu1498nd-ux'
    ex.creator     = EXTENSION_CREATOR
    Sketchup.register_extension(ex, true)
    file_loaded(__FILE__)
  end
end
