# frozen_string_literal: true

module Kaisoku
  class EntityResult < Struct.new(:entity, :payload, :dependencies, :collection_skipped, :error, keyword_init: true)
    def passed?
      payload[:status] == "passed"
    end

    def failed?
      payload[:status] == "failed" || error
    end

    def status
      return "error" if error

      payload[:status]
    end
  end
end
