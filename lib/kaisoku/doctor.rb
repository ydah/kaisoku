# frozen_string_literal: true

module Kaisoku
  class Doctor
    def initialize(test_map:, preload_server: nil)
      @test_map = test_map
      @preload_server = preload_server
    end

    def report
      stats = @test_map.stats

      [
        "Kaisoku doctor",
        "map: #{@test_map.path}",
        "schema_version: #{stats[:schema_version]}",
        "ruby_version: #{stats[:ruby_version]}",
        "adapter: #{stats[:adapter]}",
        "entities: #{stats[:entities]}",
        "dependencies: #{stats[:dependencies]}",
        preload_line,
        warnings_line
      ].join("\n")
    end

    private

    def warnings_line
      warnings = @test_map.health_warnings
      return "warnings: none" if warnings.empty?

      "warnings: #{warnings.join(", ")}"
    end

    def preload_line
      return "preload: unavailable" unless @preload_server

      status = @preload_server.status
      line = "preload: generation=#{status[:generation]}, loaded_files=#{status[:loaded_files]}, " \
             "last_restart=#{status[:last_restart_reason]}"
      return line if status[:healthy]

      "#{line}, disabled=#{status[:disabled_reason]}"
    end
  end
end
