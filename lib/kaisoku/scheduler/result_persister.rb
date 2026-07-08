# frozen_string_literal: true

module Kaisoku
  module Scheduler
    class ResultPersister
      def initialize(test_map:)
        @test_map = test_map
      end

      def persist(results)
        results.each_with_object({}) do |result, payloads|
          runtime_entity = runtime_entity(result)
          @test_map.upsert_entity(runtime_entity)
          persist_dependencies(runtime_entity, result)
          payloads[runtime_entity.id] = result.payload.merge(error: result.error).compact
        end
      end

      private

      def runtime_entity(result)
        result.entity.with_runtime(
          avg_duration_ms: result.payload[:duration_ms],
          last_status: result.status == 'passed' ? 'passed' : 'failed',
          last_failed_at: result.failed? ? Time.now.to_i : result.entity.last_failed_at,
          failure_count: failure_count(result)
        )
      end

      def failure_count(result)
        return result.entity.failure_count unless result.failed?

        result.entity.failure_count.to_i + 1
      end

      def persist_dependencies(entity, result)
        return if result.collection_skipped

        @test_map.replace_dependencies(entity, result.dependencies)
      end
    end
  end
end
