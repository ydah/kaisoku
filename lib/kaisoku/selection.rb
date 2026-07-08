# frozen_string_literal: true

module Kaisoku
  Selection = Struct.new(
    :entities,
    :safe,
    :fallback,
    :invalidate_map,
    :reason,
    :warnings,
    :ignored_files,
    keyword_init: true
  ) do
    def initialize(
      reason:, entities: [],
      safe: true,
      fallback: false,
      invalidate_map: false,
      warnings: [],
      ignored_files: []
    )
      super
    end

    def self.none(ignored_files: [], reason: 'checksums unchanged')
      new(entities: [], reason: reason, ignored_files: ignored_files)
    end

    def self.all(entities:, reason:, invalidate_map: false, warnings: [])
      new(
        entities: entities,
        fallback: true,
        invalidate_map: invalidate_map,
        reason: reason,
        warnings: warnings
      )
    end

    def count
      entities.length
    end

    def safe?
      safe
    end

    def fallback?
      fallback
    end
  end
end
