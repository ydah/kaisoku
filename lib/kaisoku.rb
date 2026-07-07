# frozen_string_literal: true

require_relative "kaisoku/version"
require_relative "kaisoku/entity"
require_relative "kaisoku/selection"
require_relative "kaisoku/configuration"
require_relative "kaisoku/checksum"
require_relative "kaisoku/test_map"
require_relative "kaisoku/selector"
require_relative "kaisoku/prioritizer"
require_relative "kaisoku/evaluator/metrics"
require_relative "kaisoku/evaluator/cli"
require_relative "kaisoku/coverage_collector"
require_relative "kaisoku/runner"
require_relative "kaisoku/watcher"
require_relative "kaisoku/doctor"
require_relative "kaisoku/adapter"
require_relative "kaisoku/adapters/rspec"
require_relative "kaisoku/adapters/minitest"
require_relative "kaisoku/cli"

module Kaisoku
  class Error < StandardError; end
end
