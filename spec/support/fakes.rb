# frozen_string_literal: true

module KaisokuSpecHelpers
  class FakeAdapter
    attr_reader :configuration

    def initialize(configuration, status: 'passed')
      @configuration = configuration
      @status = status
    end

    def run(entities, reporter:)
      entities.each do |entity|
        yield :entity_started, entity, {}
        yield :entity_finished, entity, { status: @status, duration_ms: 1 }
      end
    end
  end

  class FakeCollector
    def start_entity; end

    def finish_entity
      Kaisoku::CoverageCollector::Result.new(dependencies: {}, skipped: true, reason: nil)
    end
  end

  class RecordingReloader
    attr_reader :called

    def wrap_reloader
      @called = true
      yield
    end
  end

  class FakeSocket
    attr_reader :output

    def initialize(input)
      @input = input
      @output = +''
    end

    def read = @input

    def write(payload)
      @output << payload
    end

    def close; end
  end

  class FakePreloadServer
    attr_reader :disabled_reason

    def initialize(result)
      @result = result
      @disabled_reason = nil
    end

    def run
      @result
    end

    def disabled?
      !disabled_reason.nil?
    end

    def disable!(reason)
      @disabled_reason = reason
    end
  end
end
