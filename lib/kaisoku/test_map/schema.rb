# frozen_string_literal: true

require 'digest'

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
            failure_count INTEGER NOT NULL DEFAULT 0,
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
        add_column(db, 'entities', 'failure_count', 'INTEGER NOT NULL DEFAULT 0')
      end

      def write_runtime_metadata(db, adapter:, configuration:)
        write_meta(db, 'schema_version', TestMap::SCHEMA_VERSION)
        write_meta(db, 'ruby_version', RUBY_VERSION)
        write_meta(db, 'adapter', adapter)
        write_meta(db, 'gemfile_lock_hash', gemfile_lock_hash(configuration))
        write_meta(db, 'created_at', Time.now.to_i) unless meta(db, 'created_at')
      end

      def meta(db, key)
        db.get_first_value('SELECT value FROM map_meta WHERE key = ?', [key])
      end

      def write_meta(db, key, value)
        sql = <<~SQL
          INSERT INTO map_meta (key, value)
          VALUES (?, ?)
          ON CONFLICT(key) DO UPDATE SET value = excluded.value
        SQL
        db.execute(sql, [key, value.to_s])
      end

      def gemfile_lock_hash(configuration)
        path = configuration.absolute_path('Gemfile.lock')
        return '' unless File.file?(path)

        Digest::SHA256.file(path).hexdigest
      end

      def add_column(db, table, column, definition)
        db.execute("ALTER TABLE #{table} ADD COLUMN #{column} #{definition}")
      rescue SQLite3::SQLException
        nil
      end
    end
  end
end
