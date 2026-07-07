# frozen_string_literal: true

require "fileutils"
require "tmpdir"

RSpec.describe Kaisoku do
  def write_file(root, path, content)
    absolute = File.join(root, path)
    FileUtils.mkdir_p(File.dirname(absolute))
    File.write(absolute, content)
    absolute
  end

  def tmp_config(root, adapter: "rspec")
    Kaisoku::Configuration.new(
      project_root: root,
      map_path: File.join(root, ".kaisoku", "map.db"),
      adapter: adapter
    )
  end

  around do |example|
    Dir.mktmpdir("kaisoku-spec") do |root|
      @root = root
      example.run
    end
  end

  it "has a version number" do
    expect(Kaisoku::VERSION).not_to be_nil
  end

  it "ignores Ruby comments when calculating smart checksums" do
    path = write_file(@root, "lib/user.rb", "# first comment\nclass User\nend\n")
    checksum = Kaisoku::Checksum.new
    first = checksum.digest(path)

    write_file(@root, "lib/user.rb", "# different comment\nclass User\nend\n")

    expect(checksum.digest(path)).to eq(first)
  end

  it "keeps magic comments in Ruby smart checksums" do
    path = write_file(@root, "lib/user.rb", "# frozen_string_literal: true\nclass User\nend\n")
    checksum = Kaisoku::Checksum.new
    first = checksum.digest(path)

    write_file(@root, "lib/user.rb", "# frozen_string_literal: false\nclass User\nend\n")

    expect(checksum.digest(path)).not_to eq(first)
  end

  it "stores entities and maps changed files back to affected tests" do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    source = write_file(@root, "lib/user.rb", "class User\nend\n")
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[file]", file: "spec/user_spec.rb")

    map.replace_dependencies(entity, { "lib/user.rb" => Kaisoku::Checksum.new.digest(source) })

    expect(map.entities_for_changed_files(["lib/user.rb"]).map(&:id)).to eq([entity.id])
    expect(map.known_file?("lib/user.rb")).to be(true)
  end

  it "selects dependent tests when a known dependency changes" do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    source = write_file(@root, "lib/user.rb", "class User\nend\n")
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[file]", file: "spec/user_spec.rb")
    map.replace_dependencies(entity, { "lib/user.rb" => Kaisoku::Checksum.new.digest(source) })
    write_file(@root, "lib/user.rb", "class User\n  def name = 'Ada'\nend\n")

    selection = Kaisoku::Selector.new(test_map: map, configuration: config).select(
      changed_paths: ["lib/user.rb"],
      all_entities: [entity]
    )

    expect(selection).not_to be_fallback
    expect(selection.entities.map(&:id)).to eq([entity.id])
  end

  it "ignores known files when the smart checksum is unchanged" do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    source = write_file(@root, "lib/user.rb", "# old\nclass User\nend\n")
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[file]", file: "spec/user_spec.rb")
    map.replace_dependencies(entity, { "lib/user.rb" => Kaisoku::Checksum.new.digest(source) })
    write_file(@root, "lib/user.rb", "# new\nclass User\nend\n")

    selection = Kaisoku::Selector.new(test_map: map, configuration: config).select(
      changed_paths: ["lib/user.rb"],
      all_entities: [entity]
    )

    expect(selection.entities).to be_empty
    expect(selection.ignored_files).to eq(["lib/user.rb"])
  end

  it "falls back to all tests for unknown files" do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[file]", file: "spec/user_spec.rb")
    map.upsert_entity(entity)

    selection = Kaisoku::Selector.new(test_map: map, configuration: config).select(
      changed_paths: ["lib/unknown.rb"],
      all_entities: [entity]
    )

    expect(selection).to be_fallback
    expect(selection.entities).to eq([entity])
    expect(selection.reason).to include("unknown changed file")
  end

  it "falls back to all tests for boot-impact files" do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[file]", file: "spec/user_spec.rb")
    map.upsert_entity(entity)

    selection = Kaisoku::Selector.new(test_map: map, configuration: config).select(
      changed_paths: ["config/routes.rb"],
      all_entities: [entity]
    )

    expect(selection).to be_fallback
    expect(selection.reason).to include("boot-impact")
  end

  it "marks map-invalidating files for invalidation" do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[file]", file: "spec/user_spec.rb")
    map.upsert_entity(entity)

    selection = Kaisoku::Selector.new(test_map: map, configuration: config).select(
      changed_paths: ["Gemfile.lock"],
      all_entities: [entity]
    )

    expect(selection).to be_fallback
    expect(selection.invalidate_map).to be(true)
  end

  it "directly selects changed test files" do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[file]", file: "spec/user_spec.rb")
    map.upsert_entity(entity)

    selection = Kaisoku::Selector.new(test_map: map, configuration: config).select(
      changed_paths: ["spec/user_spec.rb"],
      all_entities: [entity]
    )

    expect(selection.entities.map(&:id)).to eq([entity.id])
  end

  it "prioritizes previous failures and then short tests" do
    slow = Kaisoku::Entity.new(adapter: "rspec", identifier: "slow", file: "spec/slow_spec.rb", avg_duration_ms: 500)
    fast = Kaisoku::Entity.new(adapter: "rspec", identifier: "fast", file: "spec/fast_spec.rb", avg_duration_ms: 10)
    failed = Kaisoku::Entity.new(
      adapter: "rspec",
      identifier: "failed",
      file: "spec/failed_spec.rb",
      avg_duration_ms: 100,
      last_status: "failed",
      last_failed_at: 20
    )

    expect(Kaisoku::Prioritizer.new.order([slow, fast, failed]).map(&:identifier)).to eq(%w[failed fast slow])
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
end
