# frozen_string_literal: true

module Kaisoku
  class Prioritizer
    def order(entities)
      entities.sort_by do |entity|
        [
          entity.failed? ? 0 : 1,
          -(entity.last_failed_at || 0),
          -entity.failure_count.to_i,
          entity.avg_duration_ms || Float::INFINITY,
          entity.file,
          entity.identifier
        ]
      end
    end
  end
end
