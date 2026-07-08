# frozen_string_literal: true

module Kaisoku
  module Reporters
    class TUI < Console
      def selection(selection, selected_count:, total_count:)
        clear
        @started_at = Time.now
        super
      end

      def results(results)
        failed = results.values.count { |payload| payload[:status] == 'failed' || payload[:error] }
        elapsed = Time.now - (@started_at || Time.now)
        @output.puts "status: #{failed.zero? ? 'passed' : 'failed'}"
        @output.puts "elapsed: #{format('%.2fs', elapsed)}"
        super
      end

      private

      def clear
        return unless @output.tty?

        @output.print "\e[2J\e[H"
      end
    end
  end
end
