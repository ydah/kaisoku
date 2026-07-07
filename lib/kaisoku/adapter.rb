# frozen_string_literal: true

module Kaisoku
  class Adapter
    attr_reader :configuration

    def initialize(configuration: Configuration.new)
      @configuration = configuration
    end

    def discover(_paths = nil)
      raise NotImplementedError
    end

    def run(_entities, reporter:, &_lifecycle)
      raise NotImplementedError
    end

    def entity_granularity
      :group
    end

    def before_fork(_context); end

    def after_fork(_worker_index); end

    def supports_dry_run?
      false
    end

    private

    def ruby_test_files(paths, default_dir:, suffix:)
      targets = Array(paths).compact
      targets = [default_dir] if targets.empty?

      targets.flat_map do |path|
        absolute = configuration.absolute_path(path)

        if File.directory?(absolute)
          Dir.glob(File.join(absolute, "**", "*#{suffix}")).select { |file| File.file?(file) }
        elsif File.file?(absolute) && absolute.end_with?(suffix)
          [absolute]
        else
          []
        end
      end.uniq.sort
    end

    def file_entity(file, adapter:)
      relative = configuration.relative_path(file)
      Entity.new(
        adapter: adapter,
        identifier: "#{relative}[file]",
        file: relative,
        line: 1
      )
    end
  end

  module Adapters
    module Factory
      module_function

      def build(name, configuration:)
        case name.to_s
        when "rspec"
          RSpecAdapter.new(configuration: configuration)
        when "minitest"
          MinitestAdapter.new(configuration: configuration)
        when "test-unit"
          TestUnitAdapter.new(configuration: configuration)
        when "cucumber"
          CucumberAdapter.new(configuration: configuration)
        else
          raise Error, "unknown adapter: #{name}"
        end
      end
    end
  end
end
