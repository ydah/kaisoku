# frozen_string_literal: true

require 'stringio'

module Kaisoku
  module Adapters
    class CucumberAdapter < Adapter
      ADAPTER_NAME = 'cucumber'

      def discover(paths = nil)
        feature_files(paths).flat_map { |file| scenarios_in(file) }
      end

      def run(entities, reporter:, &lifecycle)
        lifecycle ||= proc {}

        entities.each do |entity|
          started_at = monotonic_milliseconds
          lifecycle.call(:entity_started, entity, {})
          ok = run_cucumber(execution_target(entity))
          lifecycle.call(:entity_finished, entity, result_payload(ok, started_at))
        end
      end

      def entity_granularity
        :scenario
      end

      private

      def feature_files(paths)
        targets = Array(paths).compact
        targets = ['features'] if targets.empty?
        targets.flat_map { |path| feature_files_for(path) }.uniq.sort
      end

      def feature_files_for(path)
        absolute = configuration.absolute_path(path)
        return Dir.glob(File.join(absolute, '**', '*.feature')) if File.directory?(absolute)
        return [absolute] if File.file?(absolute) && absolute.end_with?('.feature')

        []
      end

      def scenarios_in(file)
        relative = configuration.relative_path(file)
        scenarios = File.readlines(file, chomp: true).filter_map.with_index(1) do |line, number|
          scenario_entity(relative, line, number)
        end
        scenarios.empty? ? [file_entity(file, adapter: ADAPTER_NAME)] : scenarios
      end

      def scenario_entity(relative, line, number)
        match = line.match(/^\s*Scenario(?: Outline)?:\s*(.+)$/)
        return nil unless match

        Entity.new(adapter: ADAPTER_NAME, identifier: "#{relative}[#{match[1]}]", file: relative, line: number)
      end

      def execution_target(entity)
        "#{configuration.absolute_path(entity.file)}:#{entity.line || 1}"
      end

      def run_cucumber(target)
        return system('cucumber', target) unless cucumber_cli_available?

        output = StringIO.new
        error = StringIO.new
        status = ::Cucumber::Cli::Main.execute([target], output, error)
        status.respond_to?(:zero?) ? status.zero? : status == true
      end

      def cucumber_cli_available?
        return true if defined?(::Cucumber::Cli::Main)

        require 'cucumber/cli/main'
        true
      rescue LoadError
        false
      end

      def result_payload(ok, started_at)
        { status: ok ? 'passed' : 'failed', exit_status: ok ? 0 : 1, duration_ms: monotonic_milliseconds - started_at }
      end

      def monotonic_milliseconds
        (Process.clock_gettime(Process::CLOCK_MONOTONIC) * 1000).to_i
      end
    end
  end
end
