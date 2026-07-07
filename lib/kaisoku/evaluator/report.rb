# frozen_string_literal: true

module Kaisoku
  module Evaluator
    class Report
      def initialize(results)
        @results = results
      end

      def render
        [
          "=== Kaisoku Evaluation Report (#{@results.length} commits) ===",
          "Safety violations : #{safety_violations}",
          "E2E time ratio    : #{format("%.1f%%", e2e_time_ratio * 100)}",
          "Fallback commits  : #{fallback_count}/#{@results.length}"
        ].join("\n")
      end

      private

      def safety_violations
        @results.count { |result| result.full_status.nonzero? && result.selected_status.zero? }
      end

      def e2e_time_ratio
        full = @results.sum(&:full_time)
        return 0.0 if full.zero?

        @results.sum(&:selected_time) / full
      end

      def fallback_count
        @results.count(&:fallback)
      end
    end
  end
end
