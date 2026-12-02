# frozen_string_literal: true

require 'json'
require 'base64'
require 'fileutils'
require 'time'

module SUAiRender
  # Stores and loads rendered image metadata locally (no cloud account or credits needed).
  module HistoryManager
    MAX_ITEMS = 40

    module_function

    def list
      path = Config.history_file
      return [] unless File.exist?(path)

      parsed = JSON.parse(File.read(path, encoding: 'UTF-8'))
      return [] unless parsed.is_a?(Array)

      parsed.select { |item| item.is_a?(Hash) && File.exist?(item['output_path'].to_s) }
    rescue StandardError
      []
    end

    def add(entry)
      items = list
      items.unshift(entry)
      items = items.first(MAX_ITEMS)
      save_all(items)
      items
    end

    def clear
      save_all([])
      []
    end

    def save_all(items)
      FileUtils.mkdir_p(File.dirname(Config.history_file))
      File.write(Config.history_file, JSON.pretty_generate(items), encoding: 'UTF-8')
    end

    def file_to_data_url(filepath)
      return nil unless filepath && File.exist?(filepath)

      bytes = File.binread(filepath)
      "data:image/png;base64,#{Base64.strict_encode64(bytes)}"
    rescue StandardError
      nil
    end
  end
end
