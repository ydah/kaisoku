# frozen_string_literal: true

require 'pathname'

module Kaisoku
  class Configuration
    DEFAULT_BOOT_GLOBS = [
      'config/**',
      'config.ru',
      'db/schema.rb',
      'db/migrate/**',
      '.env',
      '.env.*'
    ].freeze

    MAP_INVALIDATING_FILES = [
      'Gemfile.lock',
      '.ruby-version',
      '.tool-versions'
    ].freeze

    attr_reader :project_root, :map_path, :adapter, :track_paths, :method_level_threshold

    def initialize(project_root: Dir.pwd, map_path: nil, adapter: 'rspec', track_paths: [], method_level_threshold: 20)
      @project_root = File.expand_path(project_root)
      @map_path = map_path || File.join(@project_root, '.kaisoku', 'map.db')
      @adapter = adapter.to_s
      @track_paths = track_paths.map { |path| File.expand_path(path, @project_root) }
      @method_level_threshold = method_level_threshold.to_i
    end

    def relative_path(path)
      return path.to_s if path.to_s.start_with?('__')

      expanded = File.expand_path(path, project_root)
      root = Pathname.new(project_root)
      target = Pathname.new(expanded)

      target.relative_path_from(root).to_s
    rescue ArgumentError
      path.to_s
    end

    def absolute_path(path)
      File.expand_path(path, project_root)
    end

    def project_file?(path)
      expanded = File.expand_path(path)
      expanded == project_root ||
        expanded.start_with?("#{project_root}#{File::SEPARATOR}") ||
        track_paths.any? { |tracked| expanded.start_with?("#{tracked}#{File::SEPARATOR}") }
    end

    def boot_impact_file?(path)
      relative = relative_path(path)
      DEFAULT_BOOT_GLOBS.any? { |pattern| File.fnmatch?(pattern, relative, File::FNM_PATHNAME) }
    end

    def invalidates_map?(path)
      MAP_INVALIDATING_FILES.include?(relative_path(path))
    end

    def test_file?(path)
      relative = relative_path(path)
      relative.match?(%r{\A(spec/.+_spec|test/.+_test)\.rb\z})
    end
  end
end
