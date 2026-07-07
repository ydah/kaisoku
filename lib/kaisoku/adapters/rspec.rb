# frozen_string_literal: true

module Kaisoku
  module Adapters
    class RSpecAdapter < Adapter
      ADAPTER_NAME = "rspec"

      def discover(paths = nil)
        ruby_test_files(paths, default_dir: "spec", suffix: "_spec.rb").map do |file|
          file_entity(file, adapter: ADAPTER_NAME)
        end
      end

      def run(entities, reporter:, &lifecycle)
        require "rspec/core"

        lifecycle ||= proc {}

        entities.each do |entity|
          started_at = monotonic_milliseconds
          lifecycle.call(:entity_started, entity, {})
          status_code = ::RSpec::Core::Runner.run([configuration.absolute_path(entity.file)], $stderr, $stdout)
          lifecycle.call(:entity_finished, entity, result_payload(status_code, started_at))
        end
      end

      def entity_granularity
        :file
      end

      def supports_dry_run?
        true
      end

      private

      def result_payload(status_code, started_at)
        {
          status: status_code.zero? ? "passed" : "failed",
          exit_status: status_code,
          duration_ms: monotonic_milliseconds - started_at
        }
      end

      def monotonic_milliseconds
        (Process.clock_gettime(Process::CLOCK_MONOTONIC) * 1000).to_i
      end
    end
  end
end
