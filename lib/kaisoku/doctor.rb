# frozen_string_literal: true

module Kaisoku
  class Doctor
    def initialize(test_map:)
      @test_map = test_map
    end

    def report
      stats = @test_map.stats

      [
        "Kaisoku doctor",
        "map: #{@test_map.path}",
        "schema_version: #{stats[:schema_version]}",
        "ruby_version: #{stats[:ruby_version]}",
        "entities: #{stats[:entities]}",
        "dependencies: #{stats[:dependencies]}"
      ].join("\n")
    end
  end
end
