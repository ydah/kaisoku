# frozen_string_literal: true

require 'json'
require 'stringio'

module Kaisoku
  module Adapters
    class RSpecAdapter < Adapter
      ADAPTER_NAME = 'rspec'

      def discover(paths = nil)
        ruby_test_files(paths, default_dir: 'spec', suffix: '_spec.rb').flat_map { |file| groups_in(file) }
      end

      def run(entities, reporter:, &lifecycle)
        require 'rspec/core'

        lifecycle ||= proc {}

        entities.each do |entity|
          started_at = monotonic_milliseconds
          lifecycle.call(:entity_started, entity, {})
          status_code = ::RSpec::Core::Runner.run([execution_target(entity)], $stderr, $stdout)
          lifecycle.call(:entity_finished, entity, result_payload(status_code, started_at))
        end
      end

      def entity_granularity
        :group
      end

      def supports_dry_run?
        true
      end

      private

      def groups_in(file)
        dry_run = dry_run_examples_in(file)
        return dry_run unless dry_run.empty?

        relative = configuration.relative_path(file)
        groups = File.readlines(file, chomp: true).filter_map.with_index(1) do |line, number|
          group_entity(relative, line, number)
        end

        groups.empty? ? [file_entity(file, adapter: ADAPTER_NAME)] : groups
      end

      def group_entity(relative, line, number)
        match = line.match(/^\s*(?:RSpec\.)?(describe|context)\s+(.+?)(?:\s+do|\s+\{|\z)/)
        return nil unless match

        name = match[2].gsub(/\s+/, ' ').strip
        Entity.new(
          adapter: ADAPTER_NAME,
          identifier: "#{relative}[#{name}]",
          file: relative,
          line: number
        )
      end

      def dry_run_examples_in(file)
        return [] unless ENV['KAISOKU_RSPEC_DRY_RUN'] == '1'

        require 'rspec/core'
        output = StringIO.new
        error = StringIO.new
        status = ::RSpec::Core::Runner.run([configuration.absolute_path(file), '--dry-run', '--format', 'json'], error,
                                           output)
        return [] unless status.zero?

        examples_from_json(file, output.string)
      rescue StandardError
        []
      end

      def examples_from_json(file, payload)
        relative = configuration.relative_path(file)
        ::JSON.parse(payload).fetch('examples', []).map do |example|
          Entity.new(
            adapter: ADAPTER_NAME,
            identifier: "#{relative}[#{example.fetch('full_description', example['id'])}]",
            file: relative,
            line: example['line_number']
          )
        end
      rescue ::JSON::ParserError
        []
      end

      def execution_target(entity)
        return configuration.absolute_path(entity.file) unless entity.line

        "#{configuration.absolute_path(entity.file)}:#{entity.line}"
      end

      def result_payload(status_code, started_at)
        {
          status: status_code.zero? ? 'passed' : 'failed',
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
