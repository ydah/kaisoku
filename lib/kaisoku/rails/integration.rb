# frozen_string_literal: true

module Kaisoku
  module Rails
    class Integration
      DB_PATTERNS = %w[db/schema.rb db/structure.sql db/migrate/**].freeze
      ROUTE_PATTERNS = %w[config/routes.rb config/routes/**].freeze
      DB_DEPENDENCY_PREFIXES = %w[app/models db/ config/database].freeze

      def initialize(configuration: Configuration.new)
        @configuration = configuration
      end

      def rails_project?
        File.file?(@configuration.absolute_path("config/application.rb"))
      end

      def boot_impact_file?(path)
        relative = @configuration.relative_path(path)
        patterns.any? { |pattern| File.fnmatch?(pattern, relative, File::FNM_PATHNAME) }
      end

      def database_change?(path)
        relative = @configuration.relative_path(path)
        DB_PATTERNS.any? { |pattern| File.fnmatch?(pattern, relative, File::FNM_PATHNAME) }
      end

      def route_change?(path)
        relative = @configuration.relative_path(path)
        ROUTE_PATTERNS.any? { |pattern| File.fnmatch?(pattern, relative, File::FNM_PATHNAME) }
      end

      def db_dependency_prefixes
        DB_DEPENDENCY_PREFIXES
      end

      def database_name(base_name, worker_index)
        return base_name if worker_index.to_i <= 0

        "#{base_name}_#{worker_index}"
      end

      def wrap_reloader
        return yield unless defined?(::Rails) && ::Rails.respond_to?(:application)

        ::Rails.application.reloader.wrap { yield }
      end

      private

      def patterns
        DB_PATTERNS + ROUTE_PATTERNS
      end
    end
  end
end
