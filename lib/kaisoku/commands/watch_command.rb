# frozen_string_literal: true

module Kaisoku
  module Commands
    class WatchCommand
      def initialize(paths, options)
        @paths = paths
        @options = options
        @context = RuntimeContext.new(options)
      end

      def call
        watcher = watcher_class.new(
          configuration: @context.configuration,
          paths: @paths.empty? ? Watcher::DEFAULT_PATHS : @paths,
          interval: @options[:interval] || 0.2
        )

        puts "watching #{watcher.paths.join(", ")}"
        WatchSession.new(watcher: watcher, debounce: 0.05, runner: runner).start
      end

      private

      def runner
        proc do |changed_paths|
          puts "changed #{changed_paths.join(", ")}"
          RunCommand.new(changed_paths, @options.merge(all: false, failed: false)).call
        end
      end

      def watcher_class
        @options[:watcher] == "poll" ? Watcher : ListenWatcher
      end
    end
  end
end
