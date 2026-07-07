# frozen_string_literal: true

require "coverage"

module Kaisoku
  class CoverageCollector
    Result = Struct.new(:dependencies, :skipped, :reason, keyword_init: true) do
      def skipped?
        skipped
      end
    end

    def initialize(configuration: Configuration.new, checksum: Checksum.new)
      @configuration = configuration
      @checksum = checksum
      @started_by_collector = false
      @loaded_features_before = []
      @conflict_reason = nil
      @environment_tracker = EnvironmentTracker.new
    end

    def start_entity
      @loaded_features_before = $LOADED_FEATURES.dup
      @conflict_reason = nil
      @environment_tracker = EnvironmentTracker.new

      if Coverage.running? && !@started_by_collector
        @conflict_reason = "Coverage is already running; map update skipped"
        return
      end

      return if @started_by_collector

      Coverage.start(oneshot_lines: true)
      @started_by_collector = true
    end

    def finish_entity
      return Result.new(dependencies: {}, skipped: true, reason: @conflict_reason) if @conflict_reason

      coverage_files = Coverage.result(stop: false, clear: true).keys
      loaded_files = $LOADED_FEATURES - @loaded_features_before
      files = (coverage_files + loaded_files).uniq
      deps = dependency_checksums(files)
      deps[EnvironmentTracker::DEPENDENCY_KEY] = @environment_tracker.dependency.last if @environment_tracker.changed?

      Result.new(dependencies: deps, skipped: false, reason: nil)
    end

    private

    def dependency_checksums(files)
      files.each_with_object({}) do |file, deps|
        next unless tracked_file?(file)

        absolute = File.expand_path(file)
        checksum = @checksum.digest(absolute)
        next unless checksum

        deps[@configuration.relative_path(absolute)] = checksum
      end
    end

    def tracked_file?(file)
      absolute = File.expand_path(file)
      @configuration.project_file?(absolute) && File.file?(absolute)
    end
  end
end
