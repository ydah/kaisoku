# frozen_string_literal: true

RSpec.describe Kaisoku do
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
end
