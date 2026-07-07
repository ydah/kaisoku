# frozen_string_literal: true

require "json"

module Kaisoku
  module Evaluator
    class CommandResult
      attr_reader :status, :time, :output

      def initialize(status:, time:, output:)
        @status = status
        @time = time
        @output = output
      end

      def failed_ids
        results.select { |_id, payload| failed_payload?(payload) }.keys
      end

      def executed_ids
        results.keys
      end

      def selected_count
        selection["selected"]
      end

      def total_count
        selection["total"]
      end

      def selection
        parsed.fetch("selection", {})
      end

      def fallback?
        selection["fallback"] || output.include?("fallback")
      end

      private

      def results
        parsed.fetch("results", {})
      end

      def parsed
        @parsed ||= JSON.parse(json_payload)
      rescue JSON::ParserError
        { "selection" => {}, "results" => {} }
      end

      def json_payload
        start = output.rindex("{\n  \"selection\"")
        return output unless start

        output[start..]
      end

      def failed_payload?(payload)
        payload["status"] == "failed" || payload[:status] == "failed" || payload["error"] || payload[:error]
      end
    end
  end
end
