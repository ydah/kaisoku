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
      when "daemon"
        daemon_command(@argv)
      when "preload"
        preload_command(@argv)
      when "lsp"
        lsp_command(@argv)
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
      Commands::RunCommand.new(argv, options).call
    end

    def watch_command(argv)
      options = parse_common_options(argv) do |opts, parsed|
        opts.on("--interval SECONDS", Float) { |value| parsed[:interval] = value }
        opts.on("--watcher KIND") { |value| parsed[:watcher] = value }
      end

      Commands::WatchCommand.new(argv, options).call
    end

    def map_command(argv)
      options = parse_common_options(argv)
      Commands::MapCommand.new(argv, options).call
    end

    def doctor_command(argv)
      options = parse_common_options(argv)
      context = RuntimeContext.new(options)
      preload = Preload::Server.new(configuration: context.configuration) if options[:preload]

      puts Doctor.new(test_map: context.test_map, preload_server: preload).report
      0
    end

    def eval_command(argv)
      Evaluator::CLI.new(argv).call
    end

    def daemon_command(argv)
      options = parse_daemon_options(argv)
      subcommand = argv.shift
      Commands::DaemonCommand.new([subcommand] + argv, options).call
    end

    def preload_command(argv)
      options = parse_daemon_options(argv)
      subcommand = argv.shift
      Commands::PreloadCommand.new([subcommand] + argv, options).call
    end

    def lsp_command(argv)
      options = parse_common_options(argv)
      context = RuntimeContext.new(options)
      LSP::Server.new(configuration: context.configuration).start
    end

    def parse_daemon_options(argv)
      options = default_options
      parser = OptionParser.new do |opts|
        opts.on("--adapter NAME") { |value| options[:adapter] = value }
        opts.on("--map PATH") { |value| options[:map_path] = value }
        opts.on("--root PATH") { |value| options[:project_root] = value }
        opts.on("--socket PATH") { |value| options[:socket_path] = value }
      end
      parser.order!(argv)
      options
    end

    def parse_common_options(argv)
      options = default_options
      parser = OptionParser.new do |opts|
        opts.on("--adapter NAME") { |value| options[:adapter] = value }
        opts.on("--map PATH") { |value| options[:map_path] = value }
        opts.on("--root PATH") { |value| options[:project_root] = value }
        opts.on("--all") { options[:all] = true }
        opts.on("--failed") { options[:failed] = true }
        opts.on("--predictive") { options[:predictive] = true }
        opts.on("--reporter FORMAT") { |value| options[:reporter] = value }
        opts.on("--workers N", Integer) { |value| options[:workers] = value }
        opts.on("--method-threshold N", Integer) { |value| options[:method_level_threshold] = value }
        opts.on("--socket PATH") { |value| options[:socket_path] = value }
        opts.on("--preload") { options[:preload] = true }
        yield opts, options if block_given?
      end

      parser.parse!(argv)
      options
    end

    def default_options
      {
        adapter: "rspec",
        project_root: Dir.pwd,
        all: false,
        failed: false,
        predictive: false,
        reporter: "console",
        workers: 1
      }
    end

    def usage
      <<~USAGE
        Usage:
          kaisoku run [changed paths] [--all] [--failed] [--adapter rspec|minitest|test-unit|cucumber] [--workers N] [--method-threshold N]
          kaisoku watch [paths] [--adapter rspec|minitest|test-unit|cucumber] [--interval SECONDS] [--watcher listen|poll]
          kaisoku map build|export|import|hot [paths] [--adapter rspec|minitest|test-unit|cucumber]
          kaisoku doctor [--map PATH]
          kaisoku eval --total N --selected N [--ci]
          kaisoku preload start|status|refresh [paths]
          kaisoku lsp
      USAGE
    end
  end
end
