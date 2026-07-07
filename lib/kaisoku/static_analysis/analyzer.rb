# frozen_string_literal: true

require "prism"

module Kaisoku
  module StaticAnalysis
    class Analyzer
      def initialize(configuration: Configuration.new)
        @configuration = configuration
      end

      def inferred_dependencies_for_test(path)
        absolute = @configuration.absolute_path(path)
        return [] unless File.file?(absolute)

        result = Prism.parse_file(absolute)
        return [] unless result.success?

        program = result.value
        (requires(program, absolute) + constants(program)).uniq
      rescue StandardError
        []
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

      def requires(program, absolute)
        nodes(program).filter_map do |node|
          next unless node.is_a?(Prism::CallNode)
          next unless %i[require require_relative].include?(node.name)

          feature = first_string_argument(node)
          next unless feature

          require_path(feature, absolute, relative: node.name == :require_relative)
        end
      end

      def require_path(feature, absolute, relative:)
        candidate = if relative
                      File.expand_path("#{feature}.rb", File.dirname(absolute))
                    else
                      require_candidates(feature).find { |path| File.file?(path) }
                    end

        return nil unless candidate && File.file?(candidate)

        @configuration.relative_path(candidate)
      end

      def require_candidates(feature)
        [
          @configuration.absolute_path("#{feature}.rb"),
          @configuration.absolute_path("lib/#{feature}.rb"),
          @configuration.absolute_path("app/#{feature}.rb")
        ]
      end

      def constants(program)
        nodes(program).filter_map do |node|
          constant = constant_name(node)
          next unless constant

          constant_to_path(constant)
        end.select { |path| File.file?(@configuration.absolute_path(path)) }
      end

      def nodes(root)
        return enum_for(:nodes, root) unless block_given?

        yield root
        return unless root.respond_to?(:child_nodes)

        root.child_nodes.compact.each { |child| nodes(child) { |node| yield node } }
      end

      def first_string_argument(node)
        argument = node.arguments&.arguments&.first
        return unless argument.respond_to?(:unescaped)

        argument.unescaped
      end

      def constant_name(node)
        return node.name.to_s if node.is_a?(Prism::ConstantReadNode)
        return constant_path_name(node) if node.is_a?(Prism::ConstantPathNode)

        nil
      end

      def constant_path_name(node)
        parent = constant_name(node.parent)
        [parent, node.name].compact.join("::")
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
