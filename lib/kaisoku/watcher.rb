# frozen_string_literal: true

module Kaisoku
  class Watcher
    DEFAULT_PATHS = %w[app lib spec test config db].freeze
    IGNORED_PARTS = %w[.git .kaisoku].freeze

    attr_reader :configuration, :paths, :interval

    def initialize(configuration: Configuration.new, paths: DEFAULT_PATHS, interval: 0.2)
      @configuration = configuration
      @paths = Array(paths).empty? ? DEFAULT_PATHS : Array(paths)
      @interval = interval.to_f
    end

    def snapshot
      watched_files.to_h do |file|
        [configuration.relative_path(file), File.mtime(file).to_f]
      end
    end

    def changed_paths(before, after)
      (before.keys | after.keys).reject { |path| before[path] == after[path] }.sort
    end

    def each_change
      previous = snapshot

      loop do
        sleep interval
        current = snapshot
        changed = changed_paths(previous, current)

        yield changed unless changed.empty?
        previous = current
      end
    end

    private

    def watched_files
      paths.flat_map do |path|
        absolute = configuration.absolute_path(path)

        if File.directory?(absolute)
          Dir.glob(File.join(absolute, '**', '*'), File::FNM_DOTMATCH).select { |file| watchable_file?(file) }
        elsif watchable_file?(absolute)
          [absolute]
        else
          []
        end
      end.uniq.sort
    end

    def watchable_file?(path)
      return false unless File.file?(path)

      relative = configuration.relative_path(path)
      parts = relative.split(File::SEPARATOR)
      !parts.intersect?(IGNORED_PARTS)
    end
  end
end
