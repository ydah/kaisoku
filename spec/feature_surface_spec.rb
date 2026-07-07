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
    config = tmp_config(@root, method_level_threshold: 1)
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

  it "uses method-level dependencies for changed Ruby methods" do
    config = tmp_config(@root, method_level_threshold: 1)
    path = write_file(@root, "lib/user.rb", <<~RUBY)
      class User
        def a
          1
        end

        def b
          2
        end
      end
    RUBY
    method_map = Kaisoku::MethodMap.new(configuration: config)
    checksums = method_map.checksums("lib/user.rb")
    map = Kaisoku::TestMap.new(configuration: config)
    entity_a = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/a_spec.rb[A]", file: "spec/a_spec.rb")
    entity_b = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/b_spec.rb[B]", file: "spec/b_spec.rb")
    map.replace_dependencies(entity_a, { "lib/user.rb" => Kaisoku::Checksum.new.digest(path), "lib/user.rb#a" => checksums["lib/user.rb#a"] })
    map.replace_dependencies(entity_b, { "lib/user.rb" => Kaisoku::Checksum.new.digest(path), "lib/user.rb#b" => checksums["lib/user.rb#b"] })
    write_file(@root, "lib/user.rb", <<~RUBY)
      class User
        def a
          10
        end

        def b
          2
        end
      end
    RUBY

    selection = Kaisoku::Selector.new(test_map: map, configuration: config).select(
      changed_paths: ["lib/user.rb"],
      all_entities: [entity_a, entity_b]
    )

    expect(selection.entities.map(&:id)).to eq([entity_a.id])
  end

  it "uses file-level dependencies below the HyRTS method threshold" do
    config = tmp_config(@root, method_level_threshold: 3)
    path = write_file(@root, "lib/user.rb", <<~RUBY)
      class User
        def a = 1
        def b = 2
      end
    RUBY
    checksums = Kaisoku::MethodMap.new(configuration: config).checksums("lib/user.rb")
    map = Kaisoku::TestMap.new(configuration: config)
    entity_a = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/a_spec.rb[A]", file: "spec/a_spec.rb")
    entity_b = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/b_spec.rb[B]", file: "spec/b_spec.rb")
    map.replace_dependencies(entity_a, { "lib/user.rb" => Kaisoku::Checksum.new.digest(path), "lib/user.rb#a" => checksums["lib/user.rb#a"] })
    map.replace_dependencies(entity_b, { "lib/user.rb" => Kaisoku::Checksum.new.digest(path), "lib/user.rb#b" => checksums["lib/user.rb#b"] })
    write_file(@root, "lib/user.rb", <<~RUBY)
      class User
        def a = 10
        def b = 2
      end
    RUBY

    selection = Kaisoku::Selector.new(test_map: map, configuration: config).select(
      changed_paths: ["lib/user.rb"],
      all_entities: [entity_a, entity_b]
    )

    expect(selection.entities.map(&:id)).to contain_exactly(entity_a.id, entity_b.id)
  end

  it "narrows Rails schema changes to DB-dependent mapped tests" do
    config = tmp_config(@root)
    write_file(@root, "config/application.rb", "module TestApp\nend\n")
    model = write_file(@root, "app/models/user.rb", "class User\nend\n")
    db_entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/models/user_spec.rb[User]", file: "spec/models/user_spec.rb")
    other_entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/lib/foo_spec.rb[Foo]", file: "spec/lib/foo_spec.rb")
    map = Kaisoku::TestMap.new(configuration: config)
    map.replace_dependencies(db_entity, { "app/models/user.rb" => Kaisoku::Checksum.new.digest(model) })
    map.upsert_entity(other_entity)

    selection = Kaisoku::Selector.new(test_map: map, configuration: config).select(
      changed_paths: ["db/schema.rb"],
      all_entities: [db_entity, other_entity]
    )

    expect(selection.entities.map(&:id)).to eq([db_entity.id])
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

end
