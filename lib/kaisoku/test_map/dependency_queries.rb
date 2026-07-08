# frozen_string_literal: true

module Kaisoku
  class TestMap
    module DependencyQueries
      def dependencies_for(entity)
        id = entity_id(entity)
        return {} unless id

        @db.execute('SELECT dep_file, checksum FROM deps WHERE entity_id = ?', [id]).to_h do |row|
          [row['dep_file'], row['checksum']]
        end
      end

      def checksums_for_file(path)
        file = configuration.relative_path(path)
        @db.execute('SELECT DISTINCT checksum FROM deps WHERE dep_file = ?', [file]).map { |row| row['checksum'] }
      end

      def method_checksums_for_file(path)
        file = configuration.relative_path(path)
        @db.execute('SELECT dep_file, checksum FROM deps WHERE dep_file LIKE ?', ["#{file}#%"]).to_h do |row|
          [row['dep_file'], row['checksum']]
        end
      end

      def entities_for_changed_files(paths, adapter: nil)
        files = paths.map { |path| configuration.relative_path(path) }.uniq
        entities_for_dependency_keys(files, adapter: adapter)
      end

      def entities_for_dependency_keys(keys, adapter: nil)
        return [] if keys.empty?

        adapter_clause = adapter ? 'AND entities.adapter = ?' : ''
        bind = adapter ? keys + [adapter.to_s] : keys
        sql = <<~SQL
          SELECT DISTINCT entities.*
          FROM entities
          INNER JOIN deps ON deps.entity_id = entities.id
          WHERE deps.dep_file IN (#{placeholders(keys)})
          #{adapter_clause}
          ORDER BY entities.file ASC, entities.identifier ASC
        SQL
        @db.execute(sql, bind).map { |row| entity_from_row(row) }
      end

      def dependency_entity_count(path, adapter: nil)
        file = configuration.relative_path(path)
        adapter_clause = adapter ? 'AND entities.adapter = ?' : ''
        bind = adapter ? [file, adapter.to_s] : [file]
        sql = <<~SQL
          SELECT COUNT(DISTINCT deps.entity_id)
          FROM deps
          INNER JOIN entities ON entities.id = deps.entity_id
          WHERE deps.dep_file = ?
          #{adapter_clause}
        SQL
        @db.get_first_value(sql, bind).to_i
      end

      def entities_with_dependency_prefixes(prefixes, adapter: nil)
        return [] if prefixes.empty?

        clauses = prefixes.map { 'deps.dep_file LIKE ?' }.join(' OR ')
        bind = prefixes.map { |prefix| "#{prefix}%" }
        adapter_clause = adapter ? 'AND entities.adapter = ?' : ''
        bind << adapter.to_s if adapter
        sql = <<~SQL
          SELECT DISTINCT entities.*
          FROM entities
          INNER JOIN deps ON deps.entity_id = entities.id
          WHERE (#{clauses})
          #{adapter_clause}
          ORDER BY entities.file ASC, entities.identifier ASC
        SQL
        @db.execute(sql, bind).map { |row| entity_from_row(row) }
      end
    end
  end
end
