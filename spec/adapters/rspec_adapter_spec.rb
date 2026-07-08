# frozen_string_literal: true

require "json"

RSpec.describe Kaisoku::Adapters::RSpecAdapter do
  it "discovers RSpec groups" do
    write_file(@root, "spec/user_spec.rb", "RSpec.describe User do\nend\n")

    entity = described_class.new(configuration: tmp_config(@root)).discover.first

    expect(entity.identifier).to eq("spec/user_spec.rb[User]")
    expect(entity.line).to eq(1)
  end

  it "falls back to file entity when no group is present" do
    write_file(@root, "spec/user_spec.rb", "expect(true).to eq(true)\n")

    entity = described_class.new(configuration: tmp_config(@root)).discover.first

    expect(entity.identifier).to eq("spec/user_spec.rb[file]")
  end

  it "parses RSpec dry-run JSON examples" do
    adapter = described_class.new(configuration: tmp_config(@root))
    payload = JSON.generate("examples" => [{ "full_description" => "User works", "line_number" => 3 }])

    entities = adapter.send(:examples_from_json, "spec/user_spec.rb", payload)

    expect(entities.first.identifier).to eq("spec/user_spec.rb[User works]")
    expect(entities.first.line).to eq(3)
  end

  it "returns no dry-run examples for invalid JSON" do
    adapter = described_class.new(configuration: tmp_config(@root))

    expect(adapter.send(:examples_from_json, "spec/user_spec.rb", "{")).to eq([])
  end

  it "builds line-target execution paths" do
    adapter = described_class.new(configuration: tmp_config(@root))
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "id", file: "spec/user_spec.rb", line: 12)

    expect(adapter.send(:execution_target, entity)).to end_with("spec/user_spec.rb:12")
  end
end
