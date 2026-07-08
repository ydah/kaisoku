# frozen_string_literal: true

module Kaisoku
  module Reporters
    class Console
      def initialize(output: $stdout)
        @output = output
      end

      def selection(selection, selected_count:, total_count:)
        safety = selection.safe? ? 'safe' : 'unsafe'
        fallback = selection.fallback? ? ' fallback' : ''
        @output.puts "selected #{selected_count}/#{total_count} test entities (reason: #{selection.reason}) [#{safety}#{fallback}]"
        selection.warnings.each { |warning| @output.puts "warning: #{warning}" }
      end

      def results(results)
        failed = results.values.count { |payload| payload[:status] == 'failed' || payload[:error] }
        total = results.length
        @output.puts "finished #{total} test entities, #{failed} failed"
      end
    end
  end
end
