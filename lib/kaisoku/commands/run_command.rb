# frozen_string_literal: true

module Kaisoku
  module Commands
    class RunCommand
      def initialize(paths, options)
        @paths = paths
        @options = options
        @context = RuntimeContext.new(options)
      end

      def call
        all_entities = @context.adapter.discover
        selection = build_run_selection(@paths, all_entities)
        @context.test_map.clear! if selection.invalidate_map
        entities = Prioritizer.new.order(selection.entities)
        reporter.selection(selection, selected_count: entities.length, total_count: all_entities.length)
        return 0 if entities.empty?

        results = execute_entities(entities)
        reporter.results(results)
        results.values.any? { |result| result[:status] == 'failed' } ? 1 : 0
      end

      private

      def build_run_selection(paths, all_entities)
        return Selection.new(entities: all_entities, fallback: false, reason: 'all tests requested') if @options[:all]
        return failed_selection if @options[:failed]
        return predictive_selection if @options[:predictive]
        if paths.empty?
          return Selection.new(entities: all_entities, fallback: false,
                               reason: 'no change paths supplied')
        end

        Selector.new(test_map: @context.test_map, configuration: @context.configuration).select(
          changed_paths: paths,
          all_entities: all_entities
        )
      end

      def failed_selection
        Selection.new(
          entities: @context.test_map.failed_entities(adapter: @options[:adapter]),
          reason: 'previous failures'
        )
      end

      def predictive_selection
        Selection.new(
          entities: @context.test_map.failed_entities(adapter: @options[:adapter]),
          safe: false,
          reason: 'predictive mode: previous failures only',
          warnings: ['predictive selection is unsafe and may miss failures']
        )
      end

      def execute_entities(entities)
        return execute_parallel(entities) if @options[:workers].to_i > 1
        return execute_with_preload(entities) if @options[:preload]

        Runner.new(
          adapter: @context.adapter,
          test_map: @context.test_map,
          collector: CoverageCollector.new(configuration: @context.configuration),
          reporter: nil
        ).run(entities)
      end

      def execute_parallel(entities)
        results = Scheduler::ForkPool.new(
          configuration: @context.configuration,
          workers: @options[:workers]
        ).run(entities)
        Scheduler::ResultPersister.new(test_map: @context.test_map).persist(results)
      end

      def execute_with_preload(entities)
        server = Preload::Server.new(configuration: @context.configuration)
        results = Preload::FallbackRunner.new(preload_server: server).run do
          adapter = Adapters::Factory.build(@context.configuration.adapter, configuration: @context.configuration)
          collector = CoverageCollector.new(configuration: @context.configuration)
          entities.map { |entity| Worker.new(adapter: adapter, collector: collector).run(entity) }
        end
        Scheduler::ResultPersister.new(test_map: @context.test_map).persist(results)
      end

      def reporter
        @reporter ||= Reporters::Factory.build(@options[:reporter])
      end
    end
  end
end
