# frozen_string_literal: true

require "optparse"

module Kaisoku
  class CLI
    def self.start(argv)
      new(argv).call
    end

    def initialize(argv)
      @argv = argv.dup
    end

    def call
      command = @argv.shift || "help"

      case command
      when "run"
        run_command(@argv)
      when "watch"
        watch_command(@argv)
      when "map"
        map_command(@argv)
      when "doctor"
        doctor_command(@argv)
      when "eval"
        eval_command(@argv)
      when "help", "--help", "-h"
        puts usage
        0
      else
        warn "unknown command: #{command}"
        warn usage
        1
      end
    rescue Error => error
      warn "kaisoku: #{error.message}"
      1
    end
    private

    def run_command(argv)
      options = parse_common_options(argv)
      execute_run(argv, options)
    end

    def watch_command(argv)
      options = parse_common_options(argv) do |opts, parsed|
        opts.on("--interval SECONDS", Float) { |value| parsed[:interval] = value }
      end

      configuration = Configuration.new(
        project_root: options[:project_root],
        map_path: options[:map_path],
        adapter: options[:adapter]
      )
      watcher = Watcher.new(
        configuration: configuration,
        paths: argv.empty? ? Watcher::DEFAULT_PATHS : argv,
        interval: options[:interval] || 0.2
      )

      puts "watching #{watcher.paths.join(", ")}"
      watcher.each_change do |changed_paths|
        puts "changed #{changed_paths.join(", ")}"
        execute_run(changed_paths, options.merge(all: false, failed: false))
      end
    end

    def execute_run(paths, options)
      configuration, test_map, adapter = runtime(options)
      all_entities = adapter.discover
      selection = build_run_selection(paths, options, test_map, all_entities, configuration)

      test_map.clear! if selection.invalidate_map
      entities = Prioritizer.new.order(selection.entities)
      puts selection_summary(selection, entities.length, all_entities.length)
      return 0 if entities.empty?

      results = Runner.new(
        adapter: adapter,
        test_map: test_map,
        collector: CoverageCollector.new(configuration: configuration),
        reporter: nil
      ).run(entities)

      results.values.any? { |result| result[:status] == "failed" } ? 1 : 0
    end

    def map_command(argv)
      subcommand = argv.shift
      return map_build_command(argv) if subcommand == "build"

      warn "usage: kaisoku map build [--adapter NAME] [--map PATH]"
      1
    end

    def map_build_command(argv)
      options = parse_common_options(argv)
      configuration, test_map, adapter = runtime(options)
      entities = adapter.discover(argv)

      puts "building map for #{entities.length} #{options[:adapter]} entities"
      results = Runner.new(
        adapter: adapter,
        test_map: test_map,
        collector: CoverageCollector.new(configuration: configuration),
        reporter: nil
      ).run(entities)

      results.values.any? { |result| result[:status] == "failed" } ? 1 : 0
    end

    def doctor_command(argv)
      options = parse_common_options(argv)
      _configuration, test_map, _adapter = runtime(options)

      puts Doctor.new(test_map: test_map).report
      0
    end

    def eval_command(argv)
      Evaluator::CLI.new(argv).call
    end

    def build_run_selection(paths, options, test_map, all_entities, configuration)
      return Selection.new(entities: all_entities, fallback: false, reason: "all tests requested") if options[:all]
      return Selection.new(entities: test_map.failed_entities(adapter: options[:adapter]), reason: "previous failures") if options[:failed]
      if options[:predictive]
        return Selection.new(
          entities: test_map.failed_entities(adapter: options[:adapter]),
          safe: false,
          reason: "predictive mode: previous failures only",
          warnings: ["predictive selection is unsafe and may miss failures"]
        )
      end
      return Selection.new(entities: all_entities, fallback: false, reason: "no change paths supplied") if paths.empty?

      Selector.new(test_map: test_map, configuration: configuration).select(
        changed_paths: paths,
        all_entities: all_entities
      )
    end

    def runtime(options)
      configuration = Configuration.new(
        project_root: options[:project_root],
        map_path: options[:map_path],
        adapter: options[:adapter]
      )
      test_map = TestMap.new(configuration: configuration)
      adapter = Adapters::Factory.build(options[:adapter], configuration: configuration)

      [configuration, test_map, adapter]
    end

    def parse_common_options(argv)
      options = {
        adapter: "rspec",
        project_root: Dir.pwd,
        all: false,
        failed: false,
        predictive: false
      }
      parser = OptionParser.new do |opts|
        opts.on("--adapter NAME") { |value| options[:adapter] = value }
        opts.on("--map PATH") { |value| options[:map_path] = value }
        opts.on("--root PATH") { |value| options[:project_root] = value }
        opts.on("--all") { options[:all] = true }
        opts.on("--failed") { options[:failed] = true }
        opts.on("--predictive") { options[:predictive] = true }
        yield opts, options if block_given?
      end

      parser.parse!(argv)
      options
    end

    def selection_summary(selection, selected_count, total_count)
      safety = selection.safe? ? "safe" : "unsafe"
      fallback = selection.fallback? ? " fallback" : ""
      summary = "selected #{selected_count}/#{total_count} test entities (reason: #{selection.reason}) [#{safety}#{fallback}]"
      return summary if selection.warnings.empty?

      ([summary] + selection.warnings.map { |warning| "warning: #{warning}" }).join("\n")
    end

    def usage
      <<~USAGE
        Usage:
          kaisoku run [changed paths] [--all] [--failed] [--adapter rspec|minitest]
          kaisoku watch [paths] [--adapter rspec|minitest] [--interval SECONDS]
          kaisoku map build [paths] [--adapter rspec|minitest]
          kaisoku doctor [--map PATH]
          kaisoku eval --total N --selected N
      USAGE
    end
  end
end
