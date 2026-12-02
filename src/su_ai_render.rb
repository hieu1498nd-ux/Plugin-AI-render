# frozen_string_literal: true

require 'sketchup.rb'
require 'extensions.rb'

module SUAiRender
  EXTENSION_ID      = 'su_ai_render'
  EXTENSION_NAME    = 'AI Render Studio (ComfyUI)'
  EXTENSION_VERSION = '1.0.0'
  EXTENSION_CREATOR = 'hieu1498nd-ux'

  unless file_loaded?(__FILE__)
    loader_path = File.join(__dir__, 'su_ai_render', 'main')
    ex = SketchupExtension.new(EXTENSION_NAME, loader_path)
    ex.description = 'Free, open-source AI architectural rendering plugin for SketchUp 2022 Pro powered by ComfyUI (local GTX 1650 Ti 4GB VRAM optimized or remote GPU).'
    ex.version     = EXTENSION_VERSION
    ex.copyright   = 'MIT License - 2026 hieu1498nd-ux'
    ex.creator     = EXTENSION_CREATOR
    Sketchup.register_extension(ex, true)
    file_loaded(__FILE__)
  end
end
