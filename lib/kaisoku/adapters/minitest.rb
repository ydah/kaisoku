# frozen_string_literal: true

require 'rbconfig'
require 'stringio'

module Kaisoku
  module Adapters
    class MinitestAdapter < Adapter
      ADAPTER_NAME = 'minitest'

      def discover(paths = nil)
        ruby_test_files(paths, default_dir: 'test', suffix: '_test.rb').flat_map { |file| classes_in(file) }
      end

      def run(entities, reporter:, &lifecycle)
        lifecycle ||= proc {}

        entities.each do |entity|
          started_at = monotonic_milliseconds
          lifecycle.call(:entity_started, entity, {})
          result = run_entity(entity)
          lifecycle.call(:entity_finished, entity, result_payload(result, started_at))
        end
      end

      def entity_granularity
        :class
      end

      def supports_dry_run?
        true
      end

      private

      def classes_in(file)
        relative = configuration.relative_path(file)
        classes = File.readlines(file, chomp: true).filter_map.with_index(1) do |line, number|
          class_entity(relative, line, number)
        end

        classes.empty? ? [file_entity(file, adapter: ADAPTER_NAME)] : classes
      end

      def class_entity(relative, line, number)
        match = line.match(/^\s*class\s+([A-Za-z_]\w*(?:::[A-Za-z_]\w*)*)\s*<\s*(?:Minitest::Test|ActiveSupport::TestCase)/)
        return nil unless match

        Entity.new(
          adapter: ADAPTER_NAME,
          identifier: "#{relative}[#{match[1]}]",
          file: relative,
          line: number
        )
      end

      def run_entity(entity)
        require 'minitest'
        Minitest.seed ||= srand % 0xFFFF
        before = Minitest::Runnable.runnables.dup
        load configuration.absolute_path(entity.file)
        classes = selected_classes(before, entity)
        reporter = Minitest::CompositeReporter.new(Minitest::SummaryReporter.new(StringIO.new, {}))
        reporter.start
        classes.each do |klass|
          klass.runnable_methods.each { |method_name| klass.run(klass, method_name, reporter) }
        end
        reporter.report
        reporter.passed?
      end

      def class_name(entity)
        entity.identifier[/\[(.+)\]\z/, 1]
      end

      def selected_classes(before, entity)
        candidates = Minitest::Runnable.runnables - before
        return candidates unless class_name(entity)

        candidates.select { |klass| klass.name == class_name(entity) }
      end

      def result_payload(ok, started_at)
        {
          status: ok ? 'passed' : 'failed',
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
