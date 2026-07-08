# frozen_string_literal: true

module Kaisoku
  class TestMap
    module Stats
      def stats
        {
          entities: @db.get_first_value('SELECT COUNT(*) FROM entities').to_i,
          dependencies: @db.get_first_value('SELECT COUNT(*) FROM deps').to_i,
          schema_version: Schema.meta(@db, 'schema_version'),
          ruby_version: Schema.meta(@db, 'ruby_version'),
          adapter: Schema.meta(@db, 'adapter'),
          gemfile_lock_hash: Schema.meta(@db, 'gemfile_lock_hash'),
          created_at: Schema.meta(@db, 'created_at')
        }
      end
    end
  end
end
