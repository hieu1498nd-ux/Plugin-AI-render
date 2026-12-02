# frozen_string_literal: true

# Run inside SketchUp 2022 Ruby Console:
#   load 'C:/Users/ASUS/.gemini/antigravity/scratch/Plugin-AI-render/tests/test_plugin.rb'
require 'json'
require_relative '../src/su_ai_render/config'
require_relative '../src/su_ai_render/presets'
require_relative '../src/su_ai_render/history_manager'
require_relative '../src/su_ai_render/comfy_client'
require_relative '../src/su_ai_render/workflow_builder'

module SUAiRenderSelfTest
  module_function

  def assert(cond, msg)
    raise "FAIL: #{msg}" unless cond
    puts "PASS: #{msg}"
  end

  def run
    cfg = SUAiRender::Config.load
    assert(cfg['server_url'].start_with?('http'), 'Config loads default server URL')
    assert(SUAiRender::Config.normalize_server_url('127.0.0.1:8188/') == 'http://127.0.0.1:8188', 'Server URL normalizes cleanly')

    assert(SUAiRender::Presets.all.length >= 9, 'Built-in architectural presets loaded')
    assert(!SUAiRender::Presets.find('indochine_interior').nil?, 'Indochine preset exists')

    # Workflow 1: SD 1.5 Fast (GTX 1650 Ti 4GB, zero custom nodes)
    wf_fast, seed1 = SUAiRender::WorkflowBuilder.build(
      cfg.merge('workflow_profile' => 'sd15_gtx1650ti_fast', 'checkpoint' => 'realisticVision.safetensors', 'seed' => -1),
      'viewport.png'
    )
    assert(wf_fast['1']['class_type'] == 'CheckpointLoaderSimple', 'Fast workflow has CheckpointLoaderSimple')
    assert(wf_fast['2']['inputs']['image'] == 'viewport.png', 'Fast workflow binds viewport image')
    assert(seed1 > 0, 'Random seed resolved')

    # Workflow 2: SD 1.5 + Built-in Canny ControlNet
    wf_cn, _seed2 = SUAiRender::WorkflowBuilder.build(
      cfg.merge(
        'workflow_profile' => 'sd15_gtx1650ti_controlnet',
        'checkpoint' => 'realisticVision.safetensors',
        'controlnet_model' => 'control_v11p_sd15_canny.pth',
        'controlnet_type' => 'canny'
      ),
      'viewport.png'
    )
    assert(wf_cn['11']['class_type'] == 'Canny', 'ControlNet workflow uses ComfyUI built-in Canny node')
    assert(wf_cn['12']['class_type'] == 'ControlNetApplyAdvanced', 'ControlNet workflow applies ControlNetApplyAdvanced')

    # Workflow 3: Custom API JSON auto-injection
    custom_json = JSON.generate(wf_fast)
    wf_custom, _seed3 = SUAiRender::WorkflowBuilder.build(
      cfg.merge(
        'workflow_profile' => 'custom_json',
        'custom_workflow_json' => custom_json,
        'prompt' => 'vietnamese modern townhouse'
      ),
      'custom_vp.png'
    )
    assert(wf_custom['2']['inputs']['image'] == 'custom_vp.png', 'Custom JSON auto-injects LoadImage')
    assert(wf_custom['5']['inputs']['text'] == 'vietnamese modern townhouse', 'Custom JSON auto-injects positive prompt')

    puts '=== ALL SU_AI_RENDER SELF-TESTS PASSED ==='
  end
end

SUAiRenderSelfTest.run
