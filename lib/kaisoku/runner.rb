# frozen_string_literal: true

module Kaisoku
  class Runner
    def initialize(adapter:, test_map:, collector: CoverageCollector.new, reporter: nil)
      @adapter = adapter
      @test_map = test_map
      @collector = collector
      @reporter = reporter
    end

    def run(entities)
      results = {}

      @adapter.run(entities, reporter: @reporter) do |event, entity, payload = {}|
        case event
        when :entity_started
          @collector.start_entity
        when :entity_finished
          collection = @collector.finish_entity
          persist_result(entity, payload, collection)
          results[entity.id] = payload
        end
      end

      results
    end

    private

    def persist_result(entity, payload, collection)
      runtime_entity = entity.with_runtime(
        avg_duration_ms: payload[:duration_ms],
        last_status: payload[:status],
        last_failed_at: payload[:status] == "failed" ? Time.now.to_i : entity.last_failed_at
      )

      @test_map.upsert_entity(runtime_entity)
      return if collection.skipped?

      @test_map.replace_dependencies(runtime_entity, collection.dependencies)
    end
  end
end
