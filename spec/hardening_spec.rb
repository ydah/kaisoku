# frozen_string_literal: true

require "stringio"

RSpec.describe "Kaisoku hardening" do
  it "falls back to file-level dependencies when method-level keys miss" do
    config = tmp_config(@root, method_level_threshold: 1)
    path = write_file(@root, "lib/user.rb", <<~RUBY)
      class User
        def name
          "Ada"
        end
      end
    RUBY
    checksums = Kaisoku::MethodMap.new(configuration: config).checksums("lib/user.rb")
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[User]", file: "spec/user_spec.rb")
    map = Kaisoku::TestMap.new(configuration: config)
    map.replace_dependencies(entity, {
      "lib/user.rb" => Kaisoku::Checksum.new.digest(path),
      "lib/user.rb#name" => checksums["lib/user.rb#name"]
    })

    write_file(@root, "lib/user.rb", <<~RUBY)
      User::DEFAULT_NAME = "Ada"

      class User
        def name
          "Ada"
        end
      end
    RUBY

    selection = Kaisoku::Selector.new(test_map: map, configuration: config).select(
      changed_paths: ["lib/user.rb"],
      all_entities: [entity]
    )

    expect(selection.entities.map(&:id)).to eq([entity.id])
  end

  it "reports hot files from the dependency map" do
    config = tmp_config(@root)
    source = write_file(@root, "lib/shared.rb", "module Shared\nend\n")
    map = Kaisoku::TestMap.new(configuration: config)
    first = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/a_spec.rb[A]", file: "spec/a_spec.rb")
    second = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/b_spec.rb[B]", file: "spec/b_spec.rb")

    [first, second].each do |entity|
      map.replace_dependencies(entity, { "lib/shared.rb" => Kaisoku::Checksum.new.digest(source) })
    end

    expect(map.hot_files(threshold: 2, adapter: "rspec")).to eq([{ file: "lib/shared.rb", entity_count: 2 }])
  end

  it "adds conventional tests when dynamic dependencies miss them" do
    config = tmp_config(@root)
    source = write_file(@root, "lib/user.rb", "class User\nend\n")
    write_file(@root, "spec/user_spec.rb", "RSpec.describe User do\nend\n")
    mapped = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/other_spec.rb[Other]", file: "spec/other_spec.rb")
    conventional = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[User]", file: "spec/user_spec.rb")
    map = Kaisoku::TestMap.new(configuration: config)
    map.replace_dependencies(mapped, { "lib/user.rb" => Kaisoku::Checksum.new.digest(source) })
    write_file(@root, "lib/user.rb", "class User\n  def name = 'Ada'\nend\n")

    selection = Kaisoku::Selector.new(test_map: map, configuration: config).select(
      changed_paths: ["lib/user.rb"],
      all_entities: [mapped, conventional]
    )

    expect(selection.entities.map(&:id)).to contain_exactly(mapped.id, conventional.id)
    expect(selection.reason).to include("conventional test entities")
  end

  it "exposes evaluation reports as structured data" do
    result = Kaisoku::Evaluator::Replay::Result.new(
      commit: "abc",
      full_status: 1,
      selected_status: 0,
      full_time: 5.0,
      selected_time: 1.0,
      fallback: false,
      safety_violations: ["rspec:spec/user_spec.rb[User]"],
      precision: 0.25,
      apfd: 0.5,
      changed_files: ["lib/user.rb"],
      selected_count: 1,
      total_count: 4
    )

    payload = Kaisoku::Evaluator::Report.new([result]).to_h

    expect(payload[:safety_violations]).to eq(1)
    expect(payload[:selection_ratio]).to eq(0.25)
    expect(payload[:reduction_ratio]).to eq(0.75)
    expect(payload[:e2e_time_ratio]).to eq(0.2)
    expect(payload[:commits].first[:changed_files]).to eq(["lib/user.rb"])
    expect(Kaisoku::Evaluator::Report.new([result])).not_to be_safe
  end

  it "includes preload heartbeat and worker health in status" do
    server = Kaisoku::Preload::Server.new(configuration: tmp_config(@root))

    expect(server.status[:last_heartbeat_at]).to be_a(Integer)
    expect(server.status[:worker_failures]).to eq(0)
    expect(server.status[:healthy]).to be(true)
  end

  it "writes JSON and history for simple eval ratios" do
    path = File.join(@root, "eval.json")
    history = File.join(@root, "history.jsonl")

    status = nil
    original = $stdout
    $stdout = StringIO.new
    begin
      status = Kaisoku::Evaluator::CLI.new([
        "--total", "10",
        "--selected", "4",
        "--json-report", path,
        "--history", history
      ]).call
    ensure
      $stdout = original
    end
    payload = JSON.parse(File.read(path))
    record = JSON.parse(File.read(history).lines.last)

    expect(status).to eq(0)
    expect(payload["selection_ratio"]).to eq(0.4)
    expect(payload["reduction_ratio"]).to eq(0.6)
    expect(record["recorded_at"]).to be_a(Integer)
  end
end
