# frozen_string_literal: true

module Kaisoku
  class Selection < Struct.new(
    :entities,
    :safe,
    :fallback,
    :invalidate_map,
    :reason,
    :warnings,
    :ignored_files,
    keyword_init: true
  )
    def initialize(
      entities: [],
      safe: true,
      fallback: false,
      invalidate_map: false,
      reason:,
      warnings: [],
      ignored_files: []
    )
      super(
        entities: entities,
        safe: safe,
        fallback: fallback,
        invalidate_map: invalidate_map,
        reason: reason,
        warnings: warnings,
        ignored_files: ignored_files
      )
    end

    def self.none(ignored_files: [], reason: "checksums unchanged")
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
