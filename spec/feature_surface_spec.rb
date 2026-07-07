# frozen_string_literal: true

require "stringio"

RSpec.describe "Kaisoku feature surface" do
  it "reports JSON and JUnit results" do
    json_output = StringIO.new
    junit_output = StringIO.new
    selection = Kaisoku::Selection.new(entities: [], reason: "test")
    results = { "rspec:spec/user_spec.rb[user]" => { status: "failed", duration_ms: 12, error: "boom" } }

    Kaisoku::Reporters::JSON.new(output: json_output).tap do |reporter|
      reporter.selection(selection, selected_count: 1, total_count: 2)
      reporter.results(results)
    end
    Kaisoku::Reporters::JUnit.new(output: junit_output).tap do |reporter|
      reporter.selection(selection, selected_count: 1, total_count: 2)
      reporter.results(results)
    end

    expect(json_output.string).to include('"selected": 1')
    expect(junit_output.string).to include("<failure")
  end

  it "adds static analysis diagnostics before safe fallback" do
    write_file(@root, "lib/user.rb", "class User\nend\n")
    write_file(@root, "spec/user_spec.rb", "RSpec.describe User do\nend\n")
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/other_spec.rb[file]", file: "spec/other_spec.rb")
    map.upsert_entity(entity)

    selection = Kaisoku::Selector.new(test_map: map, configuration: config).select(
      changed_paths: ["lib/user.rb"],
      all_entities: [entity]
    )

    expect(selection).to be_fallback
    expect(selection.warnings.join).to include("spec/user_spec.rb")
  end

  it "discovers RSpec groups and minitest classes" do
    write_file(@root, "spec/user_spec.rb", "RSpec.describe User do\nend\n")
    write_file(@root, "test/user_test.rb", "class UserTest < Minitest::Test\nend\n")

    rspec = Kaisoku::Adapters::RSpecAdapter.new(configuration: tmp_config(@root))
    minitest = Kaisoku::Adapters::MinitestAdapter.new(configuration: tmp_config(@root, adapter: "minitest"))

    expect(rspec.discover.first.identifier).to eq("spec/user_spec.rb[User]")
    expect(minitest.discover.first.identifier).to eq("test/user_test.rb[UserTest]")
  end

  it "discovers cucumber scenarios and test-unit files" do
    write_file(@root, "features/user.feature", "Feature: user\n  Scenario: signs in\n")
    write_file(@root, "test/user_test.rb", "class UserTest\nend\n")

    cucumber = Kaisoku::Adapters::CucumberAdapter.new(configuration: tmp_config(@root, adapter: "cucumber"))
    test_unit = Kaisoku::Adapters::TestUnitAdapter.new(configuration: tmp_config(@root, adapter: "test-unit"))

    expect(cucumber.discover.first.identifier).to eq("features/user.feature[signs in]")
    expect(test_unit.discover.first.adapter).to eq("test-unit")
  end

  it "renders replay reports" do
    result = Kaisoku::Evaluator::Replay::Result.new(
      commit: "abc",
      full_status: 1,
      selected_status: 0,
      full_time: 10.0,
      selected_time: 2.0,
      fallback: true
    )

    report = Kaisoku::Evaluator::Report.new([result]).render

    expect(report).to include("Safety violations : 1")
    expect(report).to include("E2E time ratio    : 20.0%")
  end

  it "generates simple mutation candidates" do
    seeder = Kaisoku::Evaluator::MutationSeeder.new(paths: [], command: "true")
    mutations = seeder.mutations_for_source("user.rb", "active = true\nmissing = nil\n")

    expect(mutations.map(&:replacement)).to include("false")
  end

  it "tracks preload server generations" do
    config = tmp_config(@root)
    server = Kaisoku::Preload::Server.new(configuration: config)
    generation = server.generation

    expect(server.refresh_if_needed(["config/routes.rb"])).to be(true)
    expect(server.generation).to be > generation
    expect(server.status[:last_restart_reason]).to include("config/routes.rb")
  end

  it "provides Rails-specific database naming" do
    integration = Kaisoku::Rails::Integration.new(configuration: tmp_config(@root))

    expect(integration.database_name("app_test", 2)).to eq("app_test_2")
    expect(integration.boot_impact_file?("db/schema.rb")).to be(true)
  end

  it "rewrites inline snapshot matcher arguments" do
    line = "expect(value).to match_inline_snapshot(\"old\")\n"

    expect(Kaisoku::Snapshot::Inline.replace_argument(line, '"new"')).to eq(
      "expect(value).to match_inline_snapshot(\"new\")\n"
    )
  end

  it "exports and imports test maps" do
    config = tmp_config(@root)
    source = write_file(@root, "lib/user.rb", "class User\nend\n")
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[User]", file: "spec/user_spec.rb")
    original = Kaisoku::TestMap.new(configuration: config)
    original.replace_dependencies(entity, { "lib/user.rb" => Kaisoku::Checksum.new.digest(source) })

    imported_path = File.join(@root, ".kaisoku", "imported.db")
    imported = Kaisoku::TestMap.new(configuration: Kaisoku::Configuration.new(project_root: @root, map_path: imported_path))
    imported.import_json(original.export_json)

    expect(imported.entities_for_changed_files(["lib/user.rb"]).map(&:id)).to eq([entity.id])
  end

  it "tracks environment changes as meta dependencies" do
    tracker = Kaisoku::EnvironmentTracker.new(env: { "A" => "1" })

    expect(tracker.dependency.first).to eq("__ENV__")
  end

  it "serves daemon requests over MessagePack RPC" do
    cli = Class.new do
      def initialize(argv)
        @argv = argv
      end

      def call
        @argv == ["eval"] ? 0 : 1
      end
    end
    socket = FakeSocket.new(MessagePack.pack("argv" => ["eval"]))
    server = Kaisoku::Daemon::Server.new(socket_path: "/tmp/unused", cli_factory: ->(argv) { cli.new(argv) })

    server.send(:handle, socket)

    expect(MessagePack.unpack(socket.output)["status"]).to eq(0)
  end

  class FakeSocket
    attr_reader :output

    def initialize(input)
      @input = input
      @output = +""
    end

    def read = @input

    def write(payload)
      @output << payload
    end

    def close; end
  end
end
