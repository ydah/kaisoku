# frozen_string_literal: true

module Kaisoku
  class RuntimeContext
    attr_reader :options

    def initialize(options)
      @options = options
    end

    def configuration
      @configuration ||= Configuration.new(
        project_root: options[:project_root],
        map_path: options[:map_path],
        adapter: options[:adapter]
      )
    end

    def test_map
      @test_map ||= TestMap.new(configuration: configuration)
    end

    def adapter
      @adapter ||= Adapters::Factory.build(options[:adapter], configuration: configuration)
    end
  end
end
