# frozen_string_literal: true

require "rbconfig"

module Kaisoku
  module Adapters
    class MinitestAdapter < Adapter
      ADAPTER_NAME = "minitest"

      def discover(paths = nil)
        ruby_test_files(paths, default_dir: "test", suffix: "_test.rb").map do |file|
          file_entity(file, adapter: ADAPTER_NAME)
        end
      end

      def run(entities, reporter:, &lifecycle)
        lifecycle ||= proc {}

        entities.each do |entity|
          started_at = monotonic_milliseconds
          lifecycle.call(:entity_started, entity, {})
          ok = system(RbConfig.ruby, configuration.absolute_path(entity.file))
          lifecycle.call(:entity_finished, entity, result_payload(ok, started_at))
        end
      end

      def entity_granularity
        :file
      end

      def supports_dry_run?
        true
      end

      private

      def result_payload(ok, started_at)
        {
          status: ok ? "passed" : "failed",
          exit_status: ok ? 0 : 1,
          duration_ms: monotonic_milliseconds - started_at
        }
      end

      def monotonic_milliseconds
        (Process.clock_gettime(Process::CLOCK_MONOTONIC) * 1000).to_i
      end
    end
  end
end
