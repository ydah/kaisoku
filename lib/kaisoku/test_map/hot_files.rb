# frozen_string_literal: true

module Kaisoku
  class TestMap
    module HotFiles
      def hot_files(threshold: 20, limit: 20, adapter: nil)
        adapter_clause = adapter ? 'AND entities.adapter = ?' : ''
        bind = []
        bind << adapter.to_s if adapter
        bind << threshold.to_i
        bind << limit.to_i

        sql = <<~SQL
          SELECT deps.dep_file AS file, COUNT(DISTINCT deps.entity_id) AS entity_count
          FROM deps
          INNER JOIN entities ON entities.id = deps.entity_id
          WHERE substr(deps.dep_file, 1, 2) != '__'
            AND instr(deps.dep_file, '#') = 0
          #{adapter_clause}
          GROUP BY deps.dep_file
          HAVING COUNT(DISTINCT deps.entity_id) >= ?
          ORDER BY entity_count DESC, deps.dep_file ASC
          LIMIT ?
        SQL

        @db.execute(sql, bind).map do |row|
          { file: row['file'], entity_count: row['entity_count'].to_i }
        end
      end
    end
  end
end
