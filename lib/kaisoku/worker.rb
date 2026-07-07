# frozen_string_literal: true

module Kaisoku
  class Worker
    def initialize(adapter:, collector: CoverageCollector.new)
      @adapter = adapter
      @collector = collector
    end

    def run(entity)
      payload = {}
      collection = CoverageCollector::Result.new(dependencies: {}, skipped: true, reason: nil)

      @adapter.run([entity], reporter: nil) do |event, lifecycle_entity, lifecycle_payload = {}|
        case event
        when :entity_started
          @collector.start_entity
        when :entity_finished
          collection = @collector.finish_entity
          payload = lifecycle_payload
          entity = lifecycle_entity
        end
      end

      EntityResult.new(
        entity: entity,
        payload: payload,
        dependencies: collection.dependencies,
        collection_skipped: collection.skipped?
      )
    rescue StandardError => error
      EntityResult.new(
        entity: entity,
        payload: { status: "failed", duration_ms: 0 },
        dependencies: {},
        collection_skipped: true,
        error: "#{error.class}: #{error.message}"
      )
    end
  end
end
