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
      configuration, test_map, adapter = runtime(options)
      all_entities = adapter.discover
      selection = build_run_selection(argv, options, test_map, all_entities, configuration)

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
      _configuration, test_map, adapter = runtime(options)
      entities = adapter.discover(argv)

      puts "building map for #{entities.length} #{options[:adapter]} entities"
      results = Runner.new(adapter: adapter, test_map: test_map, reporter: nil).run(entities)

      results.values.any? { |result| result[:status] == "failed" } ? 1 : 0
    end

    def doctor_command(argv)
      options = parse_common_options(argv)
      _configuration, test_map, _adapter = runtime(options)
      stats = test_map.stats

      puts "Kaisoku doctor"
      puts "map: #{test_map.path}"
      puts "schema_version: #{stats[:schema_version]}"
      puts "ruby_version: #{stats[:ruby_version]}"
      puts "entities: #{stats[:entities]}"
      puts "dependencies: #{stats[:dependencies]}"
      0
    end

    def eval_command(argv)
      options = {}
      parser = OptionParser.new do |opts|
        opts.on("--total N", Integer) { |value| options[:total] = value }
        opts.on("--selected N", Integer) { |value| options[:selected] = value }
      end
      parser.parse!(argv)

      unless options[:total] && options[:selected]
        warn "usage: kaisoku eval --total N --selected N"
        return 1
      end

      ratio = Evaluator::Metrics.selection_ratio(
        selected_count: options[:selected],
        total_count: options[:total]
      )
      reduction = Evaluator::Metrics.reduction_ratio(
        selected_count: options[:selected],
        total_count: options[:total]
      )

      puts "Selection ratio: #{format("%.2f", ratio * 100)}%"
      puts "Reduction ratio: #{format("%.2f", reduction * 100)}%"
      0
    end

    def build_run_selection(paths, options, test_map, all_entities, configuration)
      return Selection.new(entities: all_entities, fallback: false, reason: "all tests requested") if options[:all]
      return Selection.new(entities: test_map.failed_entities(adapter: options[:adapter]), reason: "previous failures") if options[:failed]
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
        failed: false
      }
      parser = OptionParser.new do |opts|
        opts.on("--adapter NAME") { |value| options[:adapter] = value }
        opts.on("--map PATH") { |value| options[:map_path] = value }
        opts.on("--root PATH") { |value| options[:project_root] = value }
        opts.on("--all") { options[:all] = true }
        opts.on("--failed") { options[:failed] = true }
      end

      parser.parse!(argv)
      options
    end

    def selection_summary(selection, selected_count, total_count)
      safety = selection.safe? ? "safe" : "unsafe"
      fallback = selection.fallback? ? " fallback" : ""
      "selected #{selected_count}/#{total_count} test entities (reason: #{selection.reason}) [#{safety}#{fallback}]"
    end

    def usage
      <<~USAGE
        Usage:
          kaisoku run [changed paths] [--all] [--failed] [--adapter rspec|minitest]
          kaisoku map build [paths] [--adapter rspec|minitest]
          kaisoku doctor [--map PATH]
          kaisoku eval --total N --selected N
      USAGE
    end
  end
end
