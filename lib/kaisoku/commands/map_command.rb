# frozen_string_literal: true

require 'optparse'

module Kaisoku
  module Commands
    class MapCommand
      def initialize(argv, options)
        @argv = argv
        @context = RuntimeContext.new(options)
        @options = options
      end

      def call
        subcommand = @argv.shift
        return build if subcommand == 'build'
        return export if subcommand == 'export'
        return import if subcommand == 'import'
        return hot if subcommand == 'hot'

        warn 'usage: kaisoku map build|export|import|hot [--adapter NAME] [--map PATH]'
        1
      end

      private

      def build
        entities = @context.adapter.discover(@argv)
        seed_static_dependencies(entities)
        puts "building map for #{entities.length} #{@options[:adapter]} entities"
        results = Runner.new(
          adapter: @context.adapter,
          test_map: @context.test_map,
          collector: CoverageCollector.new(configuration: @context.configuration),
          reporter: nil
        ).run(entities)

        results.values.any? { |result| result[:status] == 'failed' } ? 1 : 0
      end

      def export
        puts @context.test_map.export_json
        0
      end

      def import
        path = @argv.shift
        payload = path ? File.read(path) : $stdin.read
        @context.test_map.import_json(payload)
        0
      end

      def hot
        options = { threshold: 20, limit: 20 }
        OptionParser.new do |opts|
          opts.on('--threshold N', Integer) { |value| options[:threshold] = value }
          opts.on('--limit N', Integer) { |value| options[:limit] = value }
        end.parse!(@argv)

        rows = @context.test_map.hot_files(
          threshold: options[:threshold],
          limit: options[:limit],
          adapter: @options[:adapter]
        )
        return puts("no hot files at threshold #{options[:threshold]}") || 0 if rows.empty?

        rows.each { |row| puts "#{row[:file]}\t#{row[:entity_count]} entities" }
        0
      end

      def seed_static_dependencies(entities)
        analyzer = StaticAnalysis::Analyzer.new(configuration: @context.configuration)
        checksum = Checksum.new

        entities.each do |entity|
          deps = analyzer.inferred_dependencies_for_test(entity.file).to_h do |path|
            [path, checksum.digest(@context.configuration.absolute_path(path))]
          end.compact
          next if deps.empty?

          @context.test_map.replace_dependencies(entity, deps)
        end
      end
    end
  end
end
