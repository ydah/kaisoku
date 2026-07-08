# frozen_string_literal: true

require 'listen'

module Kaisoku
  class ListenWatcher
    DEFAULT_PATHS = Watcher::DEFAULT_PATHS
    attr_reader :configuration, :paths

    def initialize(configuration: Configuration.new, paths: DEFAULT_PATHS, interval: 0.2)
      @configuration = configuration
      @paths = Array(paths).empty? ? DEFAULT_PATHS : Array(paths)
      @interval = interval
    end

    def each_change
      listener = Listen.to(*existing_paths, latency: @interval) do |modified, added, removed|
        changed = (modified + added + removed).map { |path| configuration.relative_path(path) }.sort
        yield changed unless changed.empty?
      end
      listener.start
      sleep
    ensure
      listener&.stop
    end

    private

    def existing_paths
      found = paths.map { |path| configuration.absolute_path(path) }.select { |path| File.exist?(path) }
      found.empty? ? [configuration.project_root] : found
    end
  end
end
