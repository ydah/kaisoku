# frozen_string_literal: true

module Kaisoku
  module Preload
    class FallbackRunner
      def initialize(preload_server:)
        @preload_server = preload_server
      end

      def run
        @preload_server.run { yield }
      rescue StandardError
        yield
      end
    end
  end
end
