# frozen_string_literal: true

require 'cgi'

module Kaisoku
  module Reporters
    class JUnit
      def initialize(output: $stdout)
        @output = output
      end

      def selection(_selection, selected_count:, total_count:)
        @selected_count = selected_count
        @total_count = total_count
      end

      def results(results)
        failures = results.values.count { |payload| payload[:status] == 'failed' || payload[:error] }
        @output.puts %(<?xml version="1.0" encoding="UTF-8"?>)
        @output.puts %(<testsuite name="kaisoku" tests="#{@selected_count || results.length}" failures="#{failures}" skipped="#{skipped_count}">)
        results.each { |id, payload| testcase(id, payload) }
        @output.puts '</testsuite>'
      end

      private

      def testcase(id, payload)
        duration = (payload[:duration_ms] || 0).to_f / 1000.0
        @output.puts %(<testcase classname="kaisoku" name="#{escape(id)}" time="#{format('%.3f', duration)}">)
        failure(payload) if payload[:status] == 'failed' || payload[:error]
        @output.puts '</testcase>'
      end

      def failure(payload)
        message = payload[:error] || payload[:status]
        @output.puts %(<failure message="#{escape(message)}">#{escape(message)}</failure>)
      end

      def skipped_count
        return 0 unless @total_count && @selected_count

        @total_count - @selected_count
      end

      def escape(value)
        CGI.escapeHTML(value.to_s)
      end
    end
  end
end
