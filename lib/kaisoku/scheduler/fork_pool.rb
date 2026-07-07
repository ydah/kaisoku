# frozen_string_literal: true

require "etc"

module Kaisoku
  module Scheduler
    class ForkPool
      def initialize(configuration:, workers: Etc.nprocessors)
        @configuration = configuration
        @workers = [workers.to_i, 1].max
      end

      def run(entities)
        pending = Array(entities).dup
        running = {}
        results = []

        until pending.empty? && running.empty?
          start_available_workers(pending, running)
          pid, status = Process.wait2
          reader, entity = running.delete(pid)
          results << read_result(reader, entity, status)
        end

        results
      end

      private

      def start_available_workers(pending, running)
        while running.length < @workers && !pending.empty?
          entity = pending.shift
          reader, writer = IO.pipe
          pid = fork_worker(entity, writer)
          writer.close
          running[pid] = [reader, entity]
        end
      end

      def fork_worker(entity, writer)
        fork do
          begin
            reader = nil
            run_child(entity, writer)
          ensure
            reader&.close
            writer.close
          end
          exit! 0
        end
      end

      def run_child(entity, writer)
        configuration = Configuration.new(
          project_root: @configuration.project_root,
          map_path: @configuration.map_path,
          adapter: @configuration.adapter
        )
        adapter = Adapters::Factory.build(configuration.adapter, configuration: configuration)
        collector = CoverageCollector.new(configuration: configuration)
        result = Worker.new(adapter: adapter, collector: collector).run(entity)
        Marshal.dump(result, writer)
      end

      def read_result(reader, entity, status)
        result = Marshal.load(reader)
        return result if status.success?

        EntityResult.new(
          entity: entity,
          payload: { status: "failed", duration_ms: 0 },
          dependencies: result.dependencies,
          collection_skipped: true,
          error: "worker exited with status #{status.exitstatus}"
        )
      rescue StandardError => error
        EntityResult.new(
          entity: entity,
          payload: { status: "failed", duration_ms: 0 },
          dependencies: {},
          collection_skipped: true,
          error: "#{error.class}: #{error.message}"
        )
      ensure
        reader.close
      end
    end
  end
end
