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
end
