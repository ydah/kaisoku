# frozen_string_literal: true

module Kaisoku
  module Snapshot
    module RSpec
      def self.install
        return unless defined?(::RSpec::Matchers)

        ::RSpec::Matchers.define :match_inline_snapshot do |expected|
          match do |actual|
            location = caller_locations.find { |frame| frame.path.end_with?("_spec.rb") }
            Inline.matches?(actual, expected, location: location)
          end

          failure_message do |actual|
            "expected #{actual.inspect} to match inline snapshot #{expected.inspect}"
          end
        end
      end
    end
  end
end
