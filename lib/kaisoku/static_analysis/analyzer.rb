# frozen_string_literal: true

module Kaisoku
  module StaticAnalysis
    class Analyzer
      CONSTANT_PATTERN = /\b[A-Z][A-Za-z0-9_:]*\b/
      REQUIRE_PATTERN = /^\s*require(?:_relative)?\s+["']([^"']+)["']/

      def initialize(configuration: Configuration.new)
        @configuration = configuration
      end

      def inferred_dependencies_for_test(path)
        absolute = @configuration.absolute_path(path)
        return [] unless File.file?(absolute)

        source = File.read(absolute)
        (requires(source, absolute) + constants(source)).uniq
      end

      def conventional_tests_for(path)
        relative = @configuration.relative_path(path)
        stem = relative.sub(%r{\A(app|lib)/}, "").sub(/\.rb\z/, "")
        candidates = [
          "spec/#{stem}_spec.rb",
          "test/#{stem}_test.rb"
        ]

        candidates.select { |candidate| File.file?(@configuration.absolute_path(candidate)) }
      end

      private

      def requires(source, absolute)
        source.scan(REQUIRE_PATTERN).flatten.filter_map do |feature|
          require_path(feature, absolute)
        end
      end

      def require_path(feature, absolute)
        candidate = if feature.start_with?(".")
                      File.expand_path("#{feature}.rb", File.dirname(absolute))
                    else
                      @configuration.absolute_path("#{feature}.rb")
                    end

        File.file?(candidate) ? @configuration.relative_path(candidate) : nil
      end

      def constants(source)
        source.scan(CONSTANT_PATTERN).map do |constant|
          constant_to_path(constant)
        end.select { |path| File.file?(@configuration.absolute_path(path)) }
      end

      def constant_to_path(constant)
        basename = constant.split("::").map { |part| underscore(part) }.join("/")
        "app/#{basename}.rb"
      end

      def underscore(value)
        value
          .gsub(/([A-Z]+)([A-Z][a-z])/, "\\1_\\2")
          .gsub(/([a-z\d])([A-Z])/, "\\1_\\2")
          .downcase
      end
    end
  end
end
