# frozen_string_literal: true

module Kaisoku
  class TestMap
    module Schema
      module_function

      def setup(db)
        db.execute_batch(<<~SQL)
          PRAGMA foreign_keys = ON;

          CREATE TABLE IF NOT EXISTS map_meta (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          );

          CREATE TABLE IF NOT EXISTS entities (
            id INTEGER PRIMARY KEY,
            adapter TEXT NOT NULL,
            identifier TEXT NOT NULL,
            file TEXT NOT NULL,
            line INTEGER,
            avg_duration_ms INTEGER,
            last_status TEXT,
            last_failed_at INTEGER,
            UNIQUE(adapter, identifier)
          );

          CREATE TABLE IF NOT EXISTS deps (
            entity_id INTEGER NOT NULL,
            dep_file TEXT NOT NULL,
            checksum TEXT NOT NULL,
            granularity TEXT NOT NULL DEFAULT 'file',
            PRIMARY KEY(entity_id, dep_file, granularity),
            FOREIGN KEY(entity_id) REFERENCES entities(id) ON DELETE CASCADE
          );

          CREATE INDEX IF NOT EXISTS idx_deps_file ON deps(dep_file);
        SQL
      end

      def write_runtime_metadata(db, adapter:)
        write_meta(db, "schema_version", TestMap::SCHEMA_VERSION)
        write_meta(db, "ruby_version", RUBY_VERSION)
        write_meta(db, "adapter", adapter)
      end

      def meta(db, key)
        db.get_first_value("SELECT value FROM map_meta WHERE key = ?", [key])
      end

      def write_meta(db, key, value)
        sql = <<~SQL
          INSERT INTO map_meta (key, value)
          VALUES (?, ?)
          ON CONFLICT(key) DO UPDATE SET value = excluded.value
        SQL
        db.execute(sql, [key, value.to_s])
      end
    end
  end
end
