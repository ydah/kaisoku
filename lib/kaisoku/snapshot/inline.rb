# frozen_string_literal: true

module Kaisoku
  module Snapshot
    module Inline
      module_function

      def matches?(actual, expected, location:)
        return update(actual, location) if update?

        actual == expected
      end

      def update(actual, location)
        return true unless location && File.file?(location.path)

        lines = File.readlines(location.path)
        index = location.lineno - 1
        replace_in_lines(lines, index, actual)
        File.write(location.path, lines.join)
        true
      end

      def update?
        ENV["KAISOKU_UPDATE_SNAPSHOTS"] == "1"
      end

      def replace_argument(line, replacement)
        line.sub(/match_inline_snapshot\((.*)\)/, "match_inline_snapshot(#{replacement})")
      end

      def replace_in_lines(lines, index, actual)
        line = lines[index]
        if (match = line.match(/match_inline_snapshot\(<<~?['"]?([A-Z_]+)['"]?\)/))
          replace_heredoc(lines, index, match[1], actual.to_s)
        else
          lines[index] = replace_argument(line, actual.inspect)
        end
      end

      def replace_heredoc(lines, index, terminator, actual)
        finish = ((index + 1)...lines.length).find { |line_index| lines[line_index].strip == terminator }
        return unless finish

        indent = lines[index + 1][/^\s*/] || ""
        replacement = actual.lines.map { |line| "#{indent}#{line.chomp}\n" }
        lines[(index + 1)...finish] = replacement
      end
    end
  end
end
