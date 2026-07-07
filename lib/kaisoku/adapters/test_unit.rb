# frozen_string_literal: true

module Kaisoku
  module Adapters
    class TestUnitAdapter < MinitestAdapter
      ADAPTER_NAME = "test-unit"

      def discover(paths = nil)
        ruby_test_files(paths, default_dir: "test", suffix: "_test.rb").flat_map { |file| classes_in(file) }
      end

      def entity_granularity
        :class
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
        match = line.match(/^\s*class\s+([A-Za-z_]\w*(?:::[A-Za-z_]\w*)*)\s*<\s*(?:Test::Unit::TestCase|Minitest::Test|ActiveSupport::TestCase)/)
        return nil unless match

        Entity.new(adapter: ADAPTER_NAME, identifier: "#{relative}[#{match[1]}]", file: relative, line: number)
      end
    end
  end
end
