# frozen_string_literal: true

module Kaisoku
  module Preload
    class FallbackRunner
      def initialize(preload_server:)
        @preload_server = preload_server
      end

      def run
        return yield if @preload_server.disabled?

        preload_result = @preload_server.run { yield }
        return preload_result unless suspicious_result?(preload_result)

        cold_result = yield
        disable_if_different(preload_result, cold_result)
        cold_result
      rescue StandardError => error
        @preload_server.disable!("preload failed: #{error.class}: #{error.message}")
        yield
      end

      private

      def suspicious_result?(result)
        Array(result).any? do |item|
          item.respond_to?(:error) && item.error.to_s.match?(/Bootsnap|LoadError|NameError|Zeitwerk|ActiveRecord/)
        end
      end

      def disable_if_different(preload_result, cold_result)
        return if signature(preload_result) == signature(cold_result)

        @preload_server.disable!("preload result differed from cold run")
      end

      def signature(result)
        Array(result).map do |item|
          item.respond_to?(:status) ? [item.entity&.id, item.status, item.error] : item
        end
      end
    end
  end
end
