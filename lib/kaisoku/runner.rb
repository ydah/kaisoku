# frozen_string_literal: true

require_relative "rails/integration"

module Kaisoku
  class Runner
    def initialize(adapter:, test_map:, collector: CoverageCollector.new, reporter: nil, rails_integration: nil)
      @adapter = adapter
      @test_map = test_map
      @collector = collector
      @reporter = reporter
      @rails_integration = rails_integration || Rails::Integration.new(configuration: adapter.configuration)
    end

    def run(entities)
      results = []

      @rails_integration.wrap_reloader do
        @adapter.run(entities, reporter: @reporter) do |event, entity, payload = {}|
          case event
          when :entity_started
            @collector.start_entity
          when :entity_finished
            collection = @collector.finish_entity
            result = EntityResult.new(
              entity: entity,
              payload: payload,
              dependencies: collection.dependencies,
              collection_skipped: collection.skipped?
            )
            persist_result(result)
            results << result
          end
        end
      end

      results.each_with_object({}) do |result, payloads|
        payloads[result.entity.id] = result.payload
      end
    end

    private

    def persist_result(result)
      Scheduler::ResultPersister.new(test_map: @test_map).persist([result])
    end
  end
end
