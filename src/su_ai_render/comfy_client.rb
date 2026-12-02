# frozen_string_literal: true

require 'net/http'
require 'uri'
require 'json'
require 'cgi'
require 'securerandom'
require 'openssl'

module SUAiRender
  # Pure-Ruby HTTP client for ComfyUI REST API (no external gems required in SketchUp 2022).
  class ComfyClient
    attr_reader :base_url

    def initialize(base_url, open_timeout: 8, read_timeout: 30)
      @base_url     = Config.normalize_server_url(base_url)
      @open_timeout = open_timeout
      @read_timeout = read_timeout
    end

    # Checks server connectivity, GPU/VRAM info, and available models/nodes.
    def health_check
      stats = get_json('/system_stats')
      checkpoints = fetch_input_choices('CheckpointLoaderSimple', 'ckpt_name')
      controlnets = fetch_input_choices('ControlNetLoader', 'control_net_name')
      vaes        = fetch_input_choices('VAELoader', 'vae_name')
      samplers    = fetch_input_choices('KSampler', 'sampler_name')
      schedulers  = fetch_input_choices('KSampler', 'scheduler')

      preprocessors = {
        'canny_builtin' => node_available?('Canny'),
        'depth_anything' => node_available?('DepthAnythingPreprocessor') || node_available?('DepthAnythingV2Preprocessor'),
        'midas_depth' => node_available?('MiDaS-DepthMapPreprocessor'),
        'mlsd' => node_available?('M-LSDPreprocessor')
      }

      devices = stats.is_a?(Hash) ? (stats['devices'] || []) : []
      primary_gpu = devices.first || {}
      system_info = stats.is_a?(Hash) ? (stats['system'] || {}) : {}

      {
        'connected' => true,
        'server_url' => @base_url,
        'comfyui_version' => system_info['comfyui_version'] || 'unknown',
        'pytorch_version' => system_info['pytorch_version'] || '',
        'gpu_name' => primary_gpu['name'] || 'CPU / Unknown',
        'vram_total_mb' => bytes_to_mb(primary_gpu['vram_total']),
        'vram_free_mb' => bytes_to_mb(primary_gpu['vram_free']),
        'ram_total_mb' => bytes_to_mb(system_info['ram_total']),
        'checkpoints' => checkpoints,
        'controlnets' => controlnets,
        'vaes' => vaes,
        'samplers' => samplers.empty? ? default_samplers : samplers,
        'schedulers' => schedulers.empty? ? default_schedulers : schedulers,
        'preprocessors' => preprocessors
      }
    end

    # Uploads a local PNG file to ComfyUI's input directory via multipart/form-data.
    def upload_image(filepath, overwrite: true)
      raise "Không tìm thấy tệp ảnh: #{filepath}" unless File.exist?(filepath)

      uri = URI.parse("#{@base_url}/upload/image")
      boundary = "----SUAiRenderBoundary#{SecureRandom.hex(12)}"
      filename = File.basename(filepath)
      file_bytes = File.binread(filepath)

      parts = []
      parts << "--#{boundary}\r\n" \
               "Content-Disposition: form-data; name=\"type\"\r\n\r\ninput\r\n"
      parts << "--#{boundary}\r\n" \
               "Content-Disposition: form-data; name=\"overwrite\"\r\n\r\n#{overwrite ? 'true' : 'false'}\r\n"
      parts << "--#{boundary}\r\n" \
               "Content-Disposition: form-data; name=\"image\"; filename=\"#{filename}\"\r\n" \
               "Content-Type: image/png\r\n\r\n"
      parts << file_bytes
      parts << "\r\n--#{boundary}--\r\n"

      body = parts.map { |p| p.dup.force_encoding(Encoding::BINARY) }.join

      req = Net::HTTP::Post.new(uri.request_uri)
      req['Content-Type'] = "multipart/form-data; boundary=#{boundary}"
      req.body = body

      resp = perform_request(uri, req)
      data = parse_json_response(resp, 'Tải ảnh lên ComfyUI thất bại')
      unless data['name']
        raise "ComfyUI không trả về tên ảnh sau khi tải lên: #{resp.body}"
      end

      data
    end

    # Submits a ComfyUI API prompt graph and returns the prompt_id.
    def queue_prompt(workflow_hash, client_id)
      uri = URI.parse("#{@base_url}/prompt")
      payload = {
        'prompt' => workflow_hash,
        'client_id' => client_id
      }
      req = Net::HTTP::Post.new(uri.request_uri)
      req['Content-Type'] = 'application/json'
      req.body = JSON.generate(payload)

      resp = perform_request(uri, req)
      data = parse_json_response(resp, 'Gửi yêu cầu kết xuất thất bại')

      if data['error']
        details = format_node_errors(data['node_errors'])
        msg = data['error'].is_a?(Hash) ? (data['error']['message'] || data['error'].to_s) : data['error'].to_s
        raise "Lỗi quy trình ComfyUI: #{msg}#{details}"
      end

      prompt_id = data['prompt_id']
      raise "ComfyUI không trả về mã tác vụ: #{resp.body}" unless prompt_id

      prompt_id
    end

    # Fetches active and pending queue info.
    def get_queue
      get_json('/queue')
    rescue StandardError
      {}
    end

    # Fetches execution history for a specific prompt_id.
    def get_history(prompt_id)
      get_json("/history/#{CGI.escape(prompt_id.to_s)}")
    end

    # Downloads a rendered image from ComfyUI /view endpoint as raw binary PNG bytes.
    def download_image(filename, subfolder: '', type: 'output')
      query = URI.encode_www_form(
        'filename' => filename.to_s,
        'subfolder' => subfolder.to_s,
        'type' => type.to_s
      )
      uri = URI.parse("#{@base_url}/view?#{query}")
      req = Net::HTTP::Get.new(uri.request_uri)
      resp = perform_request(uri, req)
      unless resp.is_a?(Net::HTTPSuccess)
        raise "Không tải được ảnh kết quả (HTTP #{resp.code})."
      end

      resp.body.dup.force_encoding(Encoding::BINARY)
    end

    # Interrupts the currently running ComfyUI generation.
    def interrupt
      uri = URI.parse("#{@base_url}/interrupt")
      req = Net::HTTP::Post.new(uri.request_uri)
      perform_request(uri, req)
      true
    rescue StandardError
      false
    end

    private

    def get_json(path)
      uri = URI.parse("#{@base_url}#{path}")
      req = Net::HTTP::Get.new(uri.request_uri)
      resp = perform_request(uri, req)
      parse_json_response(resp, "Lỗi gọi máy chủ #{path}")
    end

    def fetch_input_choices(node_class, input_name)
      info = get_json("/object_info/#{CGI.escape(node_class)}")
      node_def = info[node_class]
      return [] unless node_def.is_a?(Hash)

      required = node_def.dig('input', 'required')
      return [] unless required.is_a?(Hash)

      spec = required[input_name]
      return [] unless spec.is_a?(Array) && spec.first.is_a?(Array)

      spec.first.map(&:to_s)
    rescue StandardError
      []
    end

    def node_available?(node_class)
      info = get_json("/object_info/#{CGI.escape(node_class)}")
      info.is_a?(Hash) && info.key?(node_class)
    rescue StandardError
      false
    end

    def perform_request(uri, req)
      http = Net::HTTP.new(uri.host, uri.port)
      http.open_timeout = @open_timeout
      http.read_timeout = @read_timeout
      if uri.scheme == 'https'
        http.use_ssl = true
        http.verify_mode = OpenSSL::SSL::VERIFY_PEER
      end
      http.request(req)
    rescue Errno::ECONNREFUSED, Errno::EHOSTUNREACH, SocketError, Net::OpenTimeout => e
      raise "Chưa kết nối được với ComfyUI tại #{@base_url}. Hãy bấm nút Bật máy chủ AI hoặc kiểm tra ComfyUI đã mở chưa."
    end

    def parse_json_response(resp, error_prefix)
      body = resp.body.to_s
      parsed = begin
                 JSON.parse(body)
               rescue JSON::ParserError
                 nil
               end

      unless resp.is_a?(Net::HTTPSuccess)
        detail = if parsed.is_a?(Hash) && parsed['error']
                   parsed['error'].is_a?(Hash) ? parsed['error']['message'] : parsed['error'].to_s
                 else
                   "HTTP #{resp.code}: #{body[0, 200]}"
                 end
        raise "#{error_prefix}: #{detail}"
      end

      parsed || {}
    end

    def format_node_errors(node_errors)
      return '' unless node_errors.is_a?(Hash) && !node_errors.empty?

      msgs = []
      node_errors.each do |node_id, err|
        next unless err.is_a?(Hash)

        errors = err['errors']
        next unless errors.is_a?(Array)

        errors.each do |item|
          msgs << "Node #{node_id}: #{item['message']} #{item['details']}".strip
        end
      end
      msgs.empty? ? '' : " (#{msgs.join('; ')})"
    end

    def bytes_to_mb(val)
      return 0 unless val

      (val.to_f / (1024.0 * 1024.0)).round
    end

    def default_samplers
      %w[euler euler_ancestral dpmpp_2m dpmpp_2m_sde dpmpp_sde uni_pc]
    end

    def default_schedulers
      %w[normal karras exponential sgm_uniform simple ddim_uniform]
    end
  end
end
