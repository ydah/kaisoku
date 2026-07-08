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
          "Selection ratio   : #{format('%.1f%%', selection_ratio * 100)}",
          "Reduction ratio   : #{format('%.1f%%', reduction_ratio * 100)}",
          "Precision         : #{format('%.1f%%', precision * 100)}",
          "APFD              : #{format('%.2f', apfd)}",
          "E2E time ratio    : #{format('%.1f%%', e2e_time_ratio * 100)}",
          "Fallback commits  : #{fallback_count}/#{@results.length}",
          diagnostics
        ].join("\n")
      end

      def to_h
        {
          commit_count: @results.length,
          safety_violations: safety_violations,
          selection_ratio: selection_ratio,
          reduction_ratio: reduction_ratio,
          precision: precision,
          apfd: apfd,
          e2e_time_ratio: e2e_time_ratio,
          fallback_count: fallback_count,
          commits: @results.map { |result| result_payload(result) }
        }
      end

      def safe?
        safety_violations.zero?
      end

      private

      def safety_violations
        @results.sum { |result| Array(result.safety_violations).length }
      end

      def precision
        return 1.0 if @results.empty?

        @results.sum { |result| result.precision || 1.0 } / @results.length
      end

      def selection_ratio
        median(selection_ratios)
      end

      def reduction_ratio
        ratios = selection_ratios
        return 0.0 if ratios.empty?

        1.0 - median(ratios)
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
        return 'Diagnostics       : none' if violations.empty?

        lines = violations.flat_map do |result|
          result.safety_violations.map { |id| "#{result.commit}: missed #{id}" }
        end
        "Diagnostics       :\n#{lines.join("\n")}"
      end

      def result_payload(result)
        {
          commit: result.commit,
          full_status: result.full_status,
          selected_status: result.selected_status,
          full_time: result.full_time,
          selected_time: result.selected_time,
          fallback: result.fallback,
          safety_violations: Array(result.safety_violations),
          precision: result.precision,
          apfd: result.apfd,
          changed_files: Array(result.changed_files),
          selected_count: result.selected_count,
          total_count: result.total_count
        }
      end

      def median(values)
        return 0.0 if values.empty?

        sorted = values.sort
        middle = sorted.length / 2
        return sorted[middle] if sorted.length.odd?

        (sorted[middle - 1] + sorted[middle]) / 2.0
      end

      def selection_ratios
        @results.filter_map do |result|
          next unless result.total_count.to_i.positive?

          result.selected_count.to_f / result.total_count
        end
      end
    end
  end
end
