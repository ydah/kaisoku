# frozen_string_literal: true

module Kaisoku
  class Entity < Struct.new(
    :adapter,
    :identifier,
    :file,
    :line,
    :avg_duration_ms,
    :last_status,
    :last_failed_at,
    :failure_count,
    keyword_init: true
  )
    def initialize(
      adapter:,
      identifier:,
      file:,
      line: nil,
      avg_duration_ms: nil,
      last_status: nil,
      last_failed_at: nil,
      failure_count: 0
    )
      super(
        adapter: adapter.to_s,
        identifier: identifier.to_s,
        file: normalize_file(file),
        line: line,
        avg_duration_ms: avg_duration_ms,
        last_status: last_status,
        last_failed_at: last_failed_at,
        failure_count: failure_count.to_i
      )
    end

    def id
      "#{adapter}:#{identifier}"
    end

    def failed?
      last_status == "failed"
    end

    def with_runtime(
      avg_duration_ms: self.avg_duration_ms,
      last_status: self.last_status,
      last_failed_at: self.last_failed_at,
      failure_count: self.failure_count
    )
      self.class.new(
        adapter: adapter,
        identifier: identifier,
        file: file,
        line: line,
        avg_duration_ms: avg_duration_ms,
        last_status: last_status,
        last_failed_at: last_failed_at,
        failure_count: failure_count
      )
    end

    def eql?(other)
      other.is_a?(Entity) && other.id == id
    end

    def hash
      id.hash
    end

    private

    def normalize_file(value)
      value.to_s.sub(%r{\A\./}, "")
    end
  end
end
