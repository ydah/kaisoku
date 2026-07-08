# frozen_string_literal: true

require 'json'

module Kaisoku
  module Reporters
    class JSON
      def initialize(output: $stdout)
        @output = output
      end

      def selection(selection, selected_count:, total_count:)
        @selection = {
          selected: selected_count,
          total: total_count,
          reason: selection.reason,
          safe: selection.safe?,
          fallback: selection.fallback?,
          warnings: selection.warnings
        }
      end

      def results(results)
        @output.puts ::JSON.pretty_generate(selection: @selection, results: results)
      end
    end
  end
end
