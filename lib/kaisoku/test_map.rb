# frozen_string_literal: true

require "fileutils"
require "sqlite3"
require_relative "test_map/health"
require_relative "test_map/schema"
require_relative "test_map/snapshot"
require_relative "test_map/stats"

module Kaisoku
  class TestMap
    include Health
    include Snapshot
    include Stats

    SCHEMA_VERSION = "1"
    attr_reader :configuration, :path

    def initialize(path: nil, configuration: Configuration.new)
      @configuration = configuration
      @path = path || configuration.map_path

      FileUtils.mkdir_p(File.dirname(@path))
      @db = SQLite3::Database.new(@path)
      @db.results_as_hash = true
      Schema.setup(@db)
      Schema.write_runtime_metadata(@db, adapter: configuration.adapter, configuration: configuration)
    end

    def upsert_entity(entity)
      sql = <<~SQL
        INSERT INTO entities (adapter, identifier, file, line, avg_duration_ms, last_status, last_failed_at, failure_count)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(adapter, identifier) DO UPDATE SET
          file = excluded.file,
          line = excluded.line,
          avg_duration_ms = COALESCE(excluded.avg_duration_ms, entities.avg_duration_ms),
          last_status = COALESCE(excluded.last_status, entities.last_status),
          last_failed_at = COALESCE(excluded.last_failed_at, entities.last_failed_at),
          failure_count = excluded.failure_count
      SQL
      @db.execute(
        sql,
        [
          entity.adapter,
          entity.identifier,
          entity.file,
          entity.line,
          entity.avg_duration_ms,
          entity.last_status,
          entity.last_failed_at,
          entity.failure_count
        ]
      )

      entity_id(entity)
    end

    def replace_dependencies(entity, dependencies, granularity: "file")
      normalized = dependencies.to_h.transform_keys { |file| configuration.relative_path(file) }

      @db.transaction do
        id = upsert_entity(entity)
        @db.execute("DELETE FROM deps WHERE entity_id = ? AND granularity = ?", [id, granularity])

        normalized.each do |file, checksum|
          @db.execute(
            "INSERT INTO deps (entity_id, dep_file, checksum, granularity) VALUES (?, ?, ?, ?)",
            [id, file, checksum, granularity]
          )
        end
      end
    end

    def dependencies_for(entity)
      id = entity_id(entity)
      return {} unless id

      @db.execute("SELECT dep_file, checksum FROM deps WHERE entity_id = ?", [id]).to_h do |row|
        [row["dep_file"], row["checksum"]]
      end
    end

    def checksums_for_file(path)
      file = configuration.relative_path(path)
      @db.execute("SELECT DISTINCT checksum FROM deps WHERE dep_file = ?", [file]).map { |row| row["checksum"] }
    end

    def entities_for_changed_files(paths, adapter: nil)
      files = paths.map { |path| configuration.relative_path(path) }.uniq
      return [] if files.empty?

      adapter_clause = adapter ? "AND entities.adapter = ?" : ""
      bind = adapter ? files + [adapter.to_s] : files

      sql = <<~SQL
        SELECT DISTINCT entities.*
        FROM entities
        INNER JOIN deps ON deps.entity_id = entities.id
        WHERE deps.dep_file IN (#{placeholders(files)})
        #{adapter_clause}
        ORDER BY entities.file ASC, entities.identifier ASC
      SQL
      rows = @db.execute(sql, bind)

      rows.map { |row| entity_from_row(row) }
    end

    def entities_for_test_files(paths, adapter: nil)
      files = paths.map { |path| configuration.relative_path(path) }.uniq
      return [] if files.empty?

      adapter_clause = adapter ? "AND adapter = ?" : ""
      bind = adapter ? files + [adapter.to_s] : files

      sql = <<~SQL
        SELECT *
        FROM entities
        WHERE file IN (#{placeholders(files)})
        #{adapter_clause}
        ORDER BY file ASC, identifier ASC
      SQL

      @db.execute(sql, bind).map { |row| entity_from_row(row) }
    end

    def all_entities(adapter: nil)
      if adapter
        rows = @db.execute("SELECT * FROM entities WHERE adapter = ? ORDER BY file ASC, identifier ASC", [adapter.to_s])
      else
        rows = @db.execute("SELECT * FROM entities ORDER BY adapter ASC, file ASC, identifier ASC")
      end

      rows.map { |row| entity_from_row(row) }
    end

    def failed_entities(adapter: nil)
      if adapter
        sql = <<~SQL
          SELECT * FROM entities WHERE adapter = ? AND last_status = 'failed'
          ORDER BY last_failed_at DESC, file ASC
        SQL
        rows = @db.execute(sql, [adapter.to_s])
      else
        sql = <<~SQL
          SELECT * FROM entities WHERE last_status = 'failed'
          ORDER BY last_failed_at DESC, file ASC
        SQL
        rows = @db.execute(sql)
      end

      rows.map { |row| entity_from_row(row) }
    end

    def known_file?(path)
      file = configuration.relative_path(path)
      dep_count = @db.get_first_value("SELECT COUNT(*) FROM deps WHERE dep_file = ?", [file])
      entity_count = @db.get_first_value("SELECT COUNT(*) FROM entities WHERE file = ?", [file])

      dep_count.to_i.positive? || entity_count.to_i.positive?
    end

    def empty?
      @db.get_first_value("SELECT COUNT(*) FROM entities").to_i.zero?
    end

    def clear!
      @db.transaction do
        @db.execute("DELETE FROM deps")
        @db.execute("DELETE FROM entities")
      end
    end

    private

    def entity_id(entity)
      @db.get_first_value(
        "SELECT id FROM entities WHERE adapter = ? AND identifier = ?",
        [entity.adapter, entity.identifier]
      )
    end

    def entity_from_row(row)
      Entity.new(
        adapter: row["adapter"],
        identifier: row["identifier"],
        file: row["file"],
        line: row["line"],
        avg_duration_ms: row["avg_duration_ms"],
        last_status: row["last_status"],
        last_failed_at: row["last_failed_at"],
        failure_count: row["failure_count"]
      )
    end

    def placeholders(values)
      (["?"] * values.length).join(", ")
    end
  end
end
