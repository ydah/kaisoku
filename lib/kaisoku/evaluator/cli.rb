# frozen_string_literal: true

require "optparse"

module Kaisoku
  module Evaluator
    class CLI
      def initialize(argv)
        @argv = argv
      end

      def call
        options = parse_options
        return usage_error unless options[:total] && options[:selected]

        puts "Selection ratio: #{format("%.2f", selection_ratio(options) * 100)}%"
        puts "Reduction ratio: #{format("%.2f", reduction_ratio(options) * 100)}%"
        0
      end

      private

      def parse_options
        options = {}
        parser = OptionParser.new do |opts|
          opts.on("--total N", Integer) { |value| options[:total] = value }
          opts.on("--selected N", Integer) { |value| options[:selected] = value }
        end
        parser.parse!(@argv)
        options
      end

      def usage_error
        warn "usage: kaisoku eval --total N --selected N"
        1
      end

      def selection_ratio(options)
        Metrics.selection_ratio(selected_count: options[:selected], total_count: options[:total])
      end

      def reduction_ratio(options)
        Metrics.reduction_ratio(selected_count: options[:selected], total_count: options[:total])
      end
    end
  end
end
