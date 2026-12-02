# frozen_string_literal: true

require 'json'
require 'base64'
require 'fileutils'
require 'securerandom'
require 'time'

require_relative 'config'
require_relative 'viewport_capture'
require_relative 'presets'
require_relative 'history_manager'
require_relative 'comfy_client'
require_relative 'comfy_launcher'
require_relative 'workflow_builder'

module SUAiRender
  # Main SketchUp 2022 UI controller and thread-safe async ComfyUI job coordinator.
  class AppController
    def initialize
      @dialog = nil
      @mutex = Mutex.new
      @event_queue = []
      @poll_timer = nil
      @active_job = nil
      @last_capture = nil
      @last_output_path = nil
    end

    def show_dialog
      if @dialog && @dialog.visible?
        @dialog.bring_to_front
        return
      end

      @dialog = UI::HtmlDialog.new(
        dialog_title: "#{EXTENSION_NAME} v#{EXTENSION_VERSION}",
        preferences_key: 'com.hieu1498nd.su_ai_render.studio',
        scrollable: true,
        resizable: true,
        width: 1120,
        height: 760,
        min_width: 820,
        min_height: 580,
        style: UI::HtmlDialog::STYLE_DIALOG
      )

      html_path = File.join(__dir__, 'ui', 'index.html')
      @dialog.set_file(html_path)
      register_callbacks(@dialog)
      @dialog.set_on_closed { stop_event_pump }
      start_event_pump
      @dialog.center
      @dialog.show
    end

    def quick_capture_and_show
      show_dialog
      handle_capture_viewport(Config.load)
    end

    def open_renders_folder
      dir = Config.load['output_dir']
      FileUtils.mkdir_p(dir)
      UI.openURL("file:///#{dir.tr('\\', '/')}")
    end

    private

    def register_callbacks(dialog)
      dialog.add_action_callback('ready') do |_ctx|
        send_init_payload
      end

      dialog.add_action_callback('save_settings') do |_ctx, json_str|
        begin
          parsed = JSON.parse(json_str.to_s)
          saved = Config.save(parsed)
          push_event('settings_saved', saved)
        rescue StandardError => e
          push_event('error', { 'message' => "Loi luu cau hinh: #{e.message}" })
        end
      end

      dialog.add_action_callback('test_connection') do |_ctx, server_url|
        handle_test_connection(server_url.to_s)
      end

      dialog.add_action_callback('launch_comfyui') do |_ctx|
        handle_launch_comfyui
      end

      dialog.add_action_callback('capture_viewport') do |_ctx, json_str|
        opts = parse_json_safe(json_str)
        handle_capture_viewport(opts)
      end

      dialog.add_action_callback('start_render') do |_ctx, json_str|
        opts = parse_json_safe(json_str)
        handle_start_render(opts)
      end

      dialog.add_action_callback('cancel_render') do |_ctx|
        handle_cancel_render
      end

      dialog.add_action_callback('save_image_as') do |_ctx, source_path|
        handle_save_image_as(source_path.to_s)
      end

      dialog.add_action_callback('open_output_folder') do |_ctx|
        open_renders_folder
      end

      dialog.add_action_callback('load_history_item') do |_ctx, json_str|
        item = parse_json_safe(json_str)
        handle_load_history_item(item)
      end

      dialog.add_action_callback('clear_history') do |_ctx|
        HistoryManager.clear
        push_event('history_updated', { 'items' => [] })
      end
    end

    def send_init_payload
      settings = Config.load
      payload = {
        'version' => EXTENSION_VERSION,
        'settings' => settings,
        'presets' => Presets.all,
        'profiles' => WorkflowBuilder.profiles,
        'history' => HistoryManager.list,
        'last_capture' => @last_capture
      }
      push_event('init', payload)
    end

    def handle_capture_viewport(opts)
      merged = Config.load.merge(opts)
      capture = ViewportCapture.capture(merged)
      @last_capture = capture
      push_event('viewport_captured', capture)
    rescue StandardError => e
      push_event('error', { 'message' => e.message })
    end

    def handle_test_connection(server_url)
      url = Config.normalize_server_url(server_url)
      Config.save({ 'server_url' => url })
      push_event('connection_testing', { 'server_url' => url })

      Thread.new do
        begin
          client = ComfyClient.new(url, open_timeout: 5, read_timeout: 15)
          info = client.health_check
          enqueue_event('connection_result', info)
        rescue StandardError => e
          # Auto-probe ComfyUI Desktop default port (8000) if 8188 failed locally
          fallback_info = try_local_port_fallback(url)
          if fallback_info
            Config.save({ 'server_url' => fallback_info['server_url'] })
            enqueue_event('connection_result', fallback_info)
          else
            detected = ComfyLauncher.detect_installation
            enqueue_event('connection_result', {
              'connected' => false,
              'server_url' => url,
              'can_launch' => !detected.nil?,
              'detected_type' => detected ? detected['type'] : nil,
              'error' => e.message
            })
          end
        end
      end
    end

    def try_local_port_fallback(url)
      alt = case url
            when %r{\Ahttp://(127\.0\.0\.1|localhost):8188\z}i
              'http://127.0.0.1:8000'
            when %r{\Ahttp://(127\.0\.0\.1|localhost):8000\z}i
              'http://127.0.0.1:8188'
            else
              nil
            end
      return nil unless alt

      ComfyClient.new(alt, open_timeout: 2, read_timeout: 8).health_check
    rescue StandardError
      nil
    end

    def handle_launch_comfyui
      info = ComfyLauncher.launch!(port: 8188)
      Config.save({ 'server_url' => info['server_url'] })
      push_event('comfy_launching', info)
    rescue StandardError => e
      push_event('error', { 'message' => e.message })
    end

    def handle_start_render(opts)
      if job_running?
        push_event('error', { 'message' => 'Dang co tien trinh render chay. Hay doi hoan tat hoac bam Huy.' })
        return
      end

      settings = Config.save(opts)
      auto_capture = opts.key?('auto_capture') ? opts['auto_capture'] : true

      # Always capture on SketchUp main thread before spawning worker thread.
      if auto_capture || @last_capture.nil? || !File.exist?(@last_capture['filepath'].to_s)
        capture = ViewportCapture.capture(settings)
        @last_capture = capture
        push_event('viewport_captured', capture)
      else
        capture = @last_capture
      end

      # Sync actual captured dimensions into settings for workflow builder
      render_settings = settings.merge(
        'width' => capture['width'],
        'height' => capture['height']
      )

      job_token = SecureRandom.hex(8)
      @mutex.synchronize do
        @active_job = {
          'token' => job_token,
          'cancelled' => false,
          'server_url' => render_settings['server_url']
        }
      end

      push_event('render_status', {
        'state' => 'starting',
        'progress' => 10,
        'message' => 'Dang tai anh viewport len ComfyUI...'
      })

      Thread.new do
        run_render_worker(job_token, render_settings, capture)
      end
    rescue StandardError => e
      clear_active_job
      push_event('render_error', { 'message' => e.message })
    end

    def run_render_worker(job_token, settings, capture)
      started_at = Time.now
      client = ComfyClient.new(settings['server_url'], open_timeout: 10, read_timeout: 60)

      uploaded = client.upload_image(capture['filepath'])
      return if job_cancelled?(job_token)

      uploaded_name = uploaded['subfolder'].to_s.empty? ? uploaded['name'] : "#{uploaded['subfolder']}/#{uploaded['name']}"

      enqueue_event('render_status', {
        'state' => 'building',
        'progress' => 20,
        'message' => 'Dang tao workflow va dua vao hang doi ComfyUI...'
      })

      workflow, resolved_seed = WorkflowBuilder.build(settings, uploaded_name)
      client_id = "su_ai_render_#{job_token}"
      prompt_id = client.queue_prompt(workflow, client_id)
      return if job_cancelled?(job_token)

      enqueue_event('render_status', {
        'state' => 'queued',
        'progress' => 30,
        'message' => "Da nhan lenh (ID: #{prompt_id[0, 8]}). Dang render tren ComfyUI..."
      })

      output_info = poll_for_result(client, prompt_id, job_token, started_at)
      return if job_cancelled?(job_token)

      enqueue_event('render_status', {
        'state' => 'downloading',
        'progress' => 92,
        'message' => 'Dang tai anh ket qua tu ComfyUI...'
      })

      image_bytes = client.download_image(
        output_info['filename'],
        subfolder: output_info['subfolder'].to_s,
        type: output_info['type'] || 'output'
      )

      output_dir = settings['output_dir'].to_s.strip
      output_dir = Config.default_output_dir if output_dir.empty?
      FileUtils.mkdir_p(output_dir)

      stamp = Time.now.strftime('%Y%m%d_%H%M%S')
      saved_name = "AI_Render_#{stamp}_s#{resolved_seed}.png"
      saved_path = File.join(output_dir, saved_name)
      File.binwrite(saved_path, image_bytes)

      # Also keep a copy of the source viewport next to renders or in temp for before/after
      elapsed = (Time.now - started_at).round(1)
      data_url = "data:image/png;base64,#{Base64.strict_encode64(image_bytes)}"

      history_entry = {
        'id' => job_token,
        'created_at' => Time.now.strftime('%Y-%m-%d %H:%M:%S'),
        'output_path' => saved_path,
        'output_name' => saved_name,
        'input_path' => capture['filepath'],
        'width' => settings['width'],
        'height' => settings['height'],
        'seed' => resolved_seed,
        'elapsed_sec' => elapsed,
        'profile' => settings['workflow_profile'],
        'checkpoint' => settings['checkpoint'],
        'prompt' => settings['prompt'].to_s[0, 200]
      }
      updated_history = HistoryManager.add(history_entry)

      @mutex.synchronize { @last_output_path = saved_path }

      enqueue_event('render_complete', {
        'output_path' => saved_path,
        'output_name' => saved_name,
        'data_url' => data_url,
        'seed' => resolved_seed,
        'elapsed_sec' => elapsed,
        'width' => settings['width'],
        'height' => settings['height'],
        'history' => updated_history
      })
    rescue StandardError => e
      unless job_cancelled?(job_token)
        enqueue_event('render_error', { 'message' => e.message })
      end
    ensure
      clear_active_job(job_token)
    end

    def poll_for_result(client, prompt_id, job_token, started_at)
      max_wait_sec = 900 # 15 minutes safety cap (4GB VRAM / high steps)
      tick = 0

      loop do
        raise 'Da huy render.' if job_cancelled?(job_token)

        elapsed = (Time.now - started_at).round
        raise 'Het thoi gian cho ComfyUI (qua 15 phut).' if elapsed > max_wait_sec

        history = client.get_history(prompt_id)
        if history.is_a?(Hash) && history[prompt_id].is_a?(Hash)
          entry = history[prompt_id]
          status = entry['status'] || {}
          if status['status_str'] == 'error'
            raise extract_execution_error(status)
          end

          img = extract_first_output_image(entry['outputs'])
          return img if img
        end

        tick += 1
        # Update progress estimate gently while waiting
        if (tick % 2).zero?
          queue = client.get_queue
          running_ids = extract_queue_ids(queue['queue_running'])
          pending_ids = extract_queue_ids(queue['queue_pending'])
          state_msg = if running_ids.include?(prompt_id)
                        "ComfyUI dang render... (#{elapsed}s)"
                      elsif pending_ids.include?(prompt_id)
                        "Dang xep hang trong ComfyUI... (#{elapsed}s)"
                      else
                        "Dang cho ket qua ComfyUI... (#{elapsed}s)"
                      end
          est_progress = [35 + (elapsed * 0.9).to_i, 88].min
          enqueue_event('render_status', {
            'state' => 'rendering',
            'progress' => est_progress,
            'message' => state_msg
          })
        end

        sleep(1.0)
      end
    end

    def extract_first_output_image(outputs)
      return nil unless outputs.is_a?(Hash)

      outputs.each_value do |node_out|
        next unless node_out.is_a?(Hash)

        images = node_out['images']
        next unless images.is_a?(Array) && !images.empty?

        first = images.first
        return first if first.is_a?(Hash) && first['filename']
      end
      nil
    end

    def extract_queue_ids(list)
      return [] unless list.is_a?(Array)

      list.map { |item| item.is_a?(Array) ? item[1].to_s : '' }
    end

    def extract_execution_error(status)
      msgs = status['messages']
      if msgs.is_a?(Array)
        err_msg = msgs.find { |m| m.is_a?(Array) && m[0] == 'execution_error' }
        if err_msg && err_msg[1].is_a?(Hash)
          ex = err_msg[1]
          return "ComfyUI gap loi tai node #{ex['node_type']}: #{ex['exception_message']}"
        end
      end
      'ComfyUI bao loi trong qua trinh thuc thi (kiem tra console ComfyUI, co the thieu VRAM).'
    end

    def handle_cancel_render
      server_url = nil
      @mutex.synchronize do
        if @active_job
          @active_job['cancelled'] = true
          server_url = @active_job['server_url']
        end
      end

      if server_url
        Thread.new do
          ComfyClient.new(server_url, open_timeout: 5, read_timeout: 8).interrupt
        end
      end

      push_event('render_cancelled', { 'message' => 'Da gui lenh huy render toi ComfyUI.' })
    end

    def handle_save_image_as(source_path)
      src = source_path.empty? ? @last_output_path.to_s : source_path
      if src.empty? || !File.exist?(src)
        push_event('error', { 'message' => 'Chua co anh render de luu.' })
        return
      end

      default_name = File.basename(src)
      dest = UI.savepanel('Luu anh AI Render', File.dirname(src), default_name)
      return unless dest

      dest = "#{dest}.png" unless dest.downcase.end_with?('.png')
      FileUtils.cp(src, dest)
      push_event('info', { 'message' => "Da luu anh thanh cong: #{dest}" })
    rescue StandardError => e
      push_event('error', { 'message' => "Loi luu file: #{e.message}" })
    end

    def handle_load_history_item(item)
      out_path = item['output_path'].to_s
      in_path  = item['input_path'].to_s
      out_url  = HistoryManager.file_to_data_url(out_path)
      in_url   = HistoryManager.file_to_data_url(in_path)

      if out_url.nil?
        push_event('error', { 'message' => 'File anh khong con ton tai tren o dia.' })
        return
      end

      @mutex.synchronize { @last_output_path = out_path }
      push_event('history_item_loaded', {
        'item' => item,
        'output_data_url' => out_url,
        'input_data_url' => in_url
      })
    end

    def job_running?
      @mutex.synchronize { !@active_job.nil? }
    end

    def job_cancelled?(token)
      @mutex.synchronize do
        @active_job.nil? || @active_job['token'] != token || @active_job['cancelled'] == true
      end
    end

    def clear_active_job(token = nil)
      @mutex.synchronize do
        if token.nil? || (@active_job && @active_job['token'] == token)
          @active_job = nil
        end
      end
    end

    def enqueue_event(name, payload)
      @mutex.synchronize do
        @event_queue << [name, payload]
      end
    end

    def start_event_pump
      stop_event_pump
      @poll_timer = UI.start_timer(0.3, true) do
        drain_events
      end
    end

    def stop_event_pump
      if @poll_timer
        UI.stop_timer(@poll_timer)
        @poll_timer = nil
      end
    end

    def drain_events
      events = []
      @mutex.synchronize do
        events = @event_queue.dup
        @event_queue.clear
      end
      events.each { |name, payload| push_event(name, payload) }
    end

    def push_event(name, payload)
      return unless @dialog && @dialog.visible?

      js = "window.SUAiRender && window.SUAiRender.receive(#{JSON.generate(name.to_s)}, #{JSON.generate(payload)});"
      @dialog.execute_script(js)
    rescue StandardError => e
      puts "[SUAiRender] execute_script error: #{e.message}"
    end

    def parse_json_safe(str)
      return {} if str.nil? || str.to_s.strip.empty?

      parsed = JSON.parse(str.to_s)
      parsed.is_a?(Hash) ? parsed : {}
    rescue JSON::ParserError
      {}
    end
  end

  class << self
    def controller
      @controller ||= AppController.new
    end

    def reload!
      files = Dir.glob(File.join(__dir__, '*.rb')).sort
      files.each { |f| load f }
      puts "[SUAiRender] Reloaded #{files.length} files."
    end
  end

  unless file_loaded?(__FILE__)
    ext_menu = UI.menu('Extensions')
    submenu = ext_menu.add_submenu(EXTENSION_NAME)
    submenu.add_item('Mo AI Render Studio') { SUAiRender.controller.show_dialog }
    submenu.add_item('Chup Viewport & Render') { SUAiRender.controller.quick_capture_and_show }
    submenu.add_item('Mo thu muc anh da Render') { SUAiRender.controller.open_renders_folder }

    toolbar = UI::Toolbar.new(EXTENSION_NAME)
    cmd = UI::Command.new('AI Render Studio') { SUAiRender.controller.show_dialog }
    cmd.tooltip = 'Mo AI Render Studio (ComfyUI - Mien phi, khong credit)'
    cmd.status_bar_text = 'Render kien truc AI tu viewport SketchUp 2022 bang ComfyUI'
    icon_path = File.join(__dir__, 'assets', 'icon.svg')
    if File.exist?(icon_path)
      cmd.small_icon = icon_path
      cmd.large_icon = icon_path
    end
    toolbar.add_item(cmd)
    toolbar.restore

    file_loaded(__FILE__)
  end
end
