# frozen_string_literal: true

module Kaisoku
  class TestMap
    module Health
      def health_warnings
        warnings = []
        warnings << 'schema version mismatch' unless stats[:schema_version] == SCHEMA_VERSION
        warnings << 'ruby version mismatch' unless stats[:ruby_version] == RUBY_VERSION
        warnings << 'adapter mismatch' unless stats[:adapter] == configuration.adapter
        warnings << 'Gemfile.lock hash mismatch' if gemfile_lock_changed?
        warnings
      end

      private

      def gemfile_lock_changed?
        current = Schema.gemfile_lock_hash(configuration)
        stored = stats[:gemfile_lock_hash]
        !stored.to_s.empty? && current != stored
      end
    end
  end
end
