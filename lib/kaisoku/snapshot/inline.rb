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
        lines[index] = replace_argument(lines[index], actual.inspect)
        File.write(location.path, lines.join)
        true
      end

      def update?
        ENV["KAISOKU_UPDATE_SNAPSHOTS"] == "1"
      end

      def replace_argument(line, replacement)
        line.sub(/match_inline_snapshot\((.*)\)/, "match_inline_snapshot(#{replacement})")
      end
    end
  end
end
