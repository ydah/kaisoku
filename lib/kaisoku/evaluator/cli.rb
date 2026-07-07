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
        return replay(options) if options[:commits]
        return mutations(options) if options[:seed_mutations]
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
          opts.on("--commits N", Integer) { |value| options[:commits] = value }
          opts.on("--branch NAME") { |value| options[:branch] = value }
          opts.on("--full-command COMMAND") { |value| options[:full_command] = value }
          opts.on("--selected-command COMMAND") { |value| options[:selected_command] = value }
          opts.on("--seed-mutations N", Integer) { |value| options[:seed_mutations] = value }
          opts.on("--mutation-command COMMAND") { |value| options[:mutation_command] = value }
          opts.on("--mutation-path PATH") { |value| (options[:mutation_paths] ||= []) << value }
        end
        parser.parse!(@argv)
        options
      end

      def usage_error
        warn "usage: kaisoku eval --total N --selected N OR kaisoku eval --commits N"
        1
      end

      def replay(options)
        puts Replay.new(
          commits: options[:commits],
          branch: options[:branch] || "HEAD",
          full_command: options[:full_command] || "ruby -Ilib exe/kaisoku run --all --reporter json",
          selected_command: options[:selected_command] || "ruby -Ilib exe/kaisoku run --reporter json"
        ).report
        0
      end

      def mutations(options)
        command = options[:mutation_command] || "ruby -Ilib exe/kaisoku run --all"
        paths = options[:mutation_paths] || ["lib"]
        puts MutationSeeder.new(paths: paths, command: command, limit: options[:seed_mutations]).report
        0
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
