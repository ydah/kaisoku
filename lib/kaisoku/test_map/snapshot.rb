# frozen_string_literal: true

require 'json'

module Kaisoku
  class TestMap
    module Snapshot
      def export_json
        ::JSON.pretty_generate(
          stats: stats,
          entities: all_entities.map { |entity| export_entity(entity) }
        )
      end

      def import_json(payload)
        data = ::JSON.parse(payload)
        Array(data['entities']).each do |row|
          entity = import_entity(row)
          replace_dependencies(entity, row.fetch('dependencies', {}))
        end
      end

      private

      def export_entity(entity)
        {
          adapter: entity.adapter,
          identifier: entity.identifier,
          file: entity.file,
          line: entity.line,
          avg_duration_ms: entity.avg_duration_ms,
          last_status: entity.last_status,
          last_failed_at: entity.last_failed_at,
          failure_count: entity.failure_count,
          dependencies: dependencies_for(entity)
        }
      end

      def import_entity(row)
        Entity.new(
          adapter: row['adapter'],
          identifier: row['identifier'],
          file: row['file'],
          line: row['line'],
          avg_duration_ms: row['avg_duration_ms'],
          last_status: row['last_status'],
          last_failed_at: row['last_failed_at'],
          failure_count: row['failure_count']
        )
      end
    end
  end
end
