# frozen_string_literal: true

module Kaisoku
  module Adapters
    class TestUnitAdapter < MinitestAdapter
      ADAPTER_NAME = "test-unit"

      def discover(paths = nil)
        ruby_test_files(paths, default_dir: "test", suffix: "_test.rb").map do |file|
          file_entity(file, adapter: ADAPTER_NAME)
        end
      end

      def entity_granularity
        :file
      end
    end
  end
end
