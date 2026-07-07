# frozen_string_literal: true

require "digest"
require "prism"

module Kaisoku
  class MethodMap
    TOP_LEVEL = "__toplevel__"

    def initialize(configuration: Configuration.new)
      @configuration = configuration
    end

    def checksums(path)
      absolute = @configuration.absolute_path(path)
      return {} unless File.file?(absolute) && File.extname(absolute) == ".rb"

      source = File.read(absolute)
      lines = source.lines
      ranges = method_ranges(source)
      ranges.to_h do |name, range|
        ["#{@configuration.relative_path(path)}##{name}", digest(lines[(range.begin - 1)..(range.end - 1)].join)]
      end.merge(top_level_checksum(path, lines, ranges.values))
    rescue StandardError
      {}
    end

    def keys_for_lines(path, touched_lines)
      absolute = @configuration.absolute_path(path)
      return [] unless File.file?(absolute) && File.extname(absolute) == ".rb"

      ranges = method_ranges(File.read(absolute))
      touched = Array(touched_lines).map(&:to_i)
      keys = ranges.filter_map do |name, range|
        "#{@configuration.relative_path(path)}##{name}" if touched.any? { |line| range.cover?(line) }
      end
      keys << "#{@configuration.relative_path(path)}##{TOP_LEVEL}" if top_level_touched?(touched, ranges.values)
      keys
    rescue StandardError
      []
    end

    private

    def method_ranges(source)
      nodes(Prism.parse(source).value).each_with_object({}) do |node, ranges|
        next unless node.is_a?(Prism::DefNode)

        ranges[node.name.to_s] = node.location.start_line..node.location.end_line
      end
    end

    def nodes(root)
      return enum_for(:nodes, root) unless block_given?

      yield root
      root.child_nodes.compact.each { |child| nodes(child) { |node| yield node } } if root.respond_to?(:child_nodes)
    end

    def top_level_checksum(path, lines, ranges)
      top_lines = lines.each_with_index.filter_map do |line, index|
        line unless ranges.any? { |range| range.cover?(index + 1) }
      end
      { "#{@configuration.relative_path(path)}##{TOP_LEVEL}" => digest(top_lines.join) }
    end

    def top_level_touched?(touched_lines, ranges)
      touched_lines.any? { |line| ranges.none? { |range| range.cover?(line) } }
    end

    def digest(source)
      Digest::SHA256.hexdigest(source)
    end
  end
end
