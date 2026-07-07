# frozen_string_literal: true

require "fileutils"
require "json"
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

        payload = ratio_payload(options)
        write_json_report(json_report_path(options), payload) if json_report_path(options)
        append_history(history_path(options), payload) if history_path(options)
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
          opts.on("--json-report PATH") { |value| options[:json_report] = value }
          opts.on("--history PATH") { |value| options[:history] = value }
          opts.on("--ci") { options[:ci] = true }
        end
        parser.parse!(@argv)
        options
      end

      def usage_error
        warn "usage: kaisoku eval --total N --selected N OR kaisoku eval --commits N"
        1
      end

      def replay(options)
        replay = Replay.new(
          commits: options[:commits],
          branch: options[:branch] || "HEAD",
          full_command: options[:full_command] || "ruby -Ilib exe/kaisoku run --all --reporter json",
          selected_command: options[:selected_command] || "ruby -Ilib exe/kaisoku run --reporter json"
        )
        report = Report.new(replay.run)
        payload = report.to_h
        write_json_report(json_report_path(options), payload) if json_report_path(options)
        append_history(history_path(options), payload) if history_path(options)
        puts report.render
        report.safe? ? 0 : 1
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

      def ratio_payload(options)
        {
          total_count: options[:total],
          selected_count: options[:selected],
          selection_ratio: selection_ratio(options),
          reduction_ratio: reduction_ratio(options)
        }
      end

      def write_json_report(path, payload)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, JSON.pretty_generate(payload))
      end

      def append_history(path, payload)
        History.new.append(path, payload)
      end

      def json_report_path(options)
        options[:json_report] || (".kaisoku/eval-report.json" if options[:ci])
      end

      def history_path(options)
        options[:history] || (".kaisoku/eval-history.jsonl" if options[:ci])
      end
    end
  end
end
