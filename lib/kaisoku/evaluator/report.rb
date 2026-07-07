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
          "Precision         : #{format("%.1f%%", precision * 100)}",
          "APFD              : #{format("%.2f", apfd)}",
          "E2E time ratio    : #{format("%.1f%%", e2e_time_ratio * 100)}",
          "Fallback commits  : #{fallback_count}/#{@results.length}",
          diagnostics
        ].join("\n")
      end

      private

      def safety_violations
        @results.sum { |result| Array(result.safety_violations).length }
      end

      def precision
        return 1.0 if @results.empty?

        @results.sum { |result| result.precision || 1.0 } / @results.length
      end

      def e2e_time_ratio
        full = @results.sum(&:full_time)
        return 0.0 if full.zero?

        @results.sum(&:selected_time) / full
      end

      def apfd
        return 1.0 if @results.empty?

        @results.sum { |result| result.apfd || 1.0 } / @results.length
      end

      def fallback_count
        @results.count(&:fallback)
      end

      def diagnostics
        violations = @results.select { |result| Array(result.safety_violations).any? }
        return "Diagnostics       : none" if violations.empty?

        lines = violations.flat_map do |result|
          result.safety_violations.map { |id| "#{result.commit}: missed #{id}" }
        end
        "Diagnostics       :\n#{lines.join("\n")}"
      end
    end
  end
end
