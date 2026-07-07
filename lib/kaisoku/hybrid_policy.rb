# frozen_string_literal: true

module Kaisoku
  class HybridPolicy
    def initialize(test_map:, configuration:)
      @test_map = test_map
      @configuration = configuration
    end

    def method_level?(path)
      @test_map.dependency_entity_count(path, adapter: @configuration.adapter) >= @configuration.method_level_threshold
    end
  end
end
