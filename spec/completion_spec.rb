# frozen_string_literal: true

require "json"
require "stringio"

RSpec.describe "Kaisoku completion coverage" do
  it "wraps worker execution in the Rails reloader boundary" do
    config = tmp_config(@root)
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[User]", file: "spec/user_spec.rb")
    wrapper = RecordingReloader.new
    result = Kaisoku::Worker.new(
      adapter: FakeAdapter.new(config),
      collector: FakeCollector.new,
      rails_integration: wrapper
    ).run(entity)

    expect(wrapper.called).to be(true)
    expect(result.status).to eq("passed")
  end

  it "wraps runner execution in the Rails reloader boundary" do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[User]", file: "spec/user_spec.rb")
    wrapper = RecordingReloader.new

    Kaisoku::Runner.new(
      adapter: FakeAdapter.new(config),
      test_map: map,
      collector: FakeCollector.new,
      rails_integration: wrapper
    ).run([entity])

    expect(wrapper.called).to be(true)
  end

  it "disables preload after preload failure and falls back cold" do
    server = Kaisoku::Preload::Server.new(configuration: tmp_config(@root))
    def server.run
      raise Kaisoku::Error, "boot exploded"
    end

    result = Kaisoku::Preload::FallbackRunner.new(preload_server: server).run { :cold }

    expect(result).to eq(:cold)
    expect(server).to be_disabled
    expect(server.disabled_reason).to include("preload failed")
  end

  it "disables preload when a boot-like error differs from cold execution" do
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[User]", file: "spec/user_spec.rb")
    preload = [
      Kaisoku::EntityResult.new(
        entity: entity,
        payload: { status: "failed" },
        dependencies: {},
        collection_skipped: true,
        error: "NameError: uninitialized constant User"
      )
    ]
    cold = [
      Kaisoku::EntityResult.new(entity: entity, payload: { status: "passed" }, dependencies: {}, collection_skipped: true)
    ]
    server = FakePreloadServer.new(preload)

    result = Kaisoku::Preload::FallbackRunner.new(preload_server: server).run { cold }

    expect(result).to eq(cold)
    expect(server.disabled_reason).to eq("preload result differed from cold run")
  end

  it "uses in-process Cucumber execution when the CLI API is available" do
    write_file(@root, "features/user.feature", "Feature: user\n  Scenario: signs in\n")
    cli = Class.new do
      def self.execute(args, output, _error)
        output << args.first
        0
      end
    end
    stub_const("Cucumber::Cli::Main", cli)
    adapter = Kaisoku::Adapters::CucumberAdapter.new(configuration: tmp_config(@root, adapter: "cucumber"))
    entity = adapter.discover.first
    events = []

    adapter.run([entity], reporter: nil) { |event, _entity, payload| events << [event, payload] }

    expect(events.last.last[:status]).to eq("passed")
  end

  it "discovers test-unit classes" do
    write_file(@root, "test/user_test.rb", "class UserTest < Test::Unit::TestCase\nend\n")
    adapter = Kaisoku::Adapters::TestUnitAdapter.new(configuration: tmp_config(@root, adapter: "test-unit"))

    expect(adapter.discover.first.identifier).to eq("test/user_test.rb[UserTest]")
  end

  it "parses RSpec dry-run JSON examples" do
    adapter = Kaisoku::Adapters::RSpecAdapter.new(configuration: tmp_config(@root))
    payload = JSON.generate("examples" => [{ "full_description" => "User works", "line_number" => 3 }])

    entities = adapter.send(:examples_from_json, "spec/user_spec.rb", payload)

    expect(entities.first.identifier).to eq("spec/user_spec.rb[User works]")
    expect(entities.first.line).to eq(3)
  end

  it "responds with LSP code lenses" do
    input = lsp_input(
      { jsonrpc: "2.0", id: 1, method: "initialize", params: {} },
      {
        jsonrpc: "2.0",
        id: 2,
        method: "textDocument/codeLens",
        params: { textDocument: { uri: "file://#{File.join(@root, "lib/user.rb")}" } }
      }
    )
    output = StringIO.new

    Kaisoku::LSP::Server.new(
      configuration: tmp_config(@root),
      io: Kaisoku::LSP::MessageIO.new(input: input, output: output)
    ).start

    expect(output.string).to include("codeLensProvider")
    expect(output.string).to include("Kaisoku: 0 selected test entities")
  end

  def lsp_input(*messages)
    StringIO.new(messages.map do |message|
      json = JSON.generate(message)
      "Content-Length: #{json.bytesize}\r\n\r\n#{json}"
    end.join)
  end

  class FakeAdapter
    attr_reader :configuration

    def initialize(configuration)
      @configuration = configuration
    end

    def run(entities, reporter:)
      entities.each do |entity|
        yield :entity_started, entity, {}
        yield :entity_finished, entity, { status: "passed", duration_ms: 1 }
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
