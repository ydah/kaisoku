# frozen_string_literal: true

RSpec.describe "Kaisoku runtime" do
  it "prioritizes previous failures and then short tests" do
    slow = Kaisoku::Entity.new(adapter: "rspec", identifier: "slow", file: "spec/slow_spec.rb", avg_duration_ms: 500)
    fast = Kaisoku::Entity.new(adapter: "rspec", identifier: "fast", file: "spec/fast_spec.rb", avg_duration_ms: 10)
    failed = Kaisoku::Entity.new(
      adapter: "rspec",
      identifier: "failed",
      file: "spec/failed_spec.rb",
      avg_duration_ms: 100,
      last_status: "failed",
      last_failed_at: 20,
      failure_count: 1
    )
    flaky = Kaisoku::Entity.new(adapter: "rspec", identifier: "flaky", file: "spec/flaky_spec.rb", failure_count: 9)

    expect(Kaisoku::Prioritizer.new.order([slow, fast, failed, flaky]).map(&:identifier)).to eq(%w[failed flaky fast slow])
  end

  it "calculates evaluator metrics" do
    order = %w[t1 t2 t3]

    expect(Kaisoku::Evaluator::Metrics.selection_ratio(selected_count: 2, total_count: 4)).to eq(0.5)
    expect(Kaisoku::Evaluator::Metrics.reduction_ratio(selected_count: 1, total_count: 4)).to eq(0.75)
    expect(Kaisoku::Evaluator::Metrics.safety_violations(full_failures: %w[t1 t2], selected_ids: %w[t1])).to eq(["t2"])
    expect(Kaisoku::Evaluator::Metrics.precision(selected_ids: %w[t1 t2], relevant_ids: %w[t2])).to eq(0.5)
    expect(Kaisoku::Evaluator::Metrics.apfd(order: order, fault_detectors: { f1: "t2", f2: "t3" })).to be_within(0.001).of(0.333)
  end

  it "discovers RSpec and minitest files through adapters" do
    write_file(@root, "spec/user_spec.rb", "RSpec.describe 'user' do\nend\n")
    write_file(@root, "test/user_test.rb", "require 'minitest/autorun'\n")
    rspec_config = tmp_config(@root, adapter: "rspec")
    minitest_config = tmp_config(@root, adapter: "minitest")

    rspec_entities = Kaisoku::Adapters::RSpecAdapter.new(configuration: rspec_config).discover
    minitest_entities = Kaisoku::Adapters::MinitestAdapter.new(configuration: minitest_config).discover

    expect(rspec_entities.map(&:file)).to eq(["spec/user_spec.rb"])
    expect(minitest_entities.map(&:file)).to eq(["test/user_test.rb"])
  end

  it "runs minitest entities in process" do
    write_file(@root, "test/user_test.rb", <<~RUBY)
      require "minitest"

      class UserTest < Minitest::Test
        def test_truth
          assert true
        end
      end
    RUBY
    adapter = Kaisoku::Adapters::MinitestAdapter.new(configuration: tmp_config(@root, adapter: "minitest"))
    entity = adapter.discover.first
    events = []

    adapter.run([entity], reporter: nil) { |event, _entity, payload| events << [event, payload] }

    expect(events.last.last[:status]).to eq("passed")
  end

  it "detects changed files with the polling watcher" do
    config = tmp_config(@root)
    write_file(@root, "lib/user.rb", "class User\nend\n")
    watcher = Kaisoku::Watcher.new(configuration: config, paths: ["lib"])
    before = watcher.snapshot
    sleep 0.01
    write_file(@root, "lib/user.rb", "class User\n  def name = 'Ada'\nend\n")
    after = watcher.snapshot

    expect(watcher.changed_paths(before, after)).to eq(["lib/user.rb"])
  end

  it "marks predictive selection as unsafe" do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(
      adapter: "rspec",
      identifier: "spec/user_spec.rb[file]",
      file: "spec/user_spec.rb",
      last_status: "failed",
      last_failed_at: 10
    )
    map.upsert_entity(entity)

    command = Kaisoku::Commands::RunCommand.new(
      [],
      {
        adapter: "rspec",
        project_root: @root,
        map_path: File.join(@root, ".kaisoku", "map.db"),
        all: false,
        failed: false,
        predictive: true,
        reporter: "console",
        workers: 1
      }
    )
    selection = command.send(
      :build_run_selection,
      [],
      [entity]
    )

    expect(selection).not_to be_safe
    expect(selection.entities.map(&:id)).to eq([entity.id])
    expect(selection.warnings.join).to include("unsafe")
  end
end
