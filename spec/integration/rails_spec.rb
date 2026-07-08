# frozen_string_literal: true

RSpec.describe Kaisoku::Rails::Integration do
  it "provides Rails-specific database naming" do
    integration = described_class.new(configuration: tmp_config(@root))

    expect(integration.database_name("app_test", 2)).to eq("app_test_2")
    expect(integration.boot_impact_file?("db/schema.rb")).to be(true)
  end

  it "detects rails projects" do
    config = tmp_config(@root)
    integration = described_class.new(configuration: config)

    expect(integration).not_to be_rails_project
    write_file(@root, "config/application.rb", "module TestApp\nend\n")
    expect(integration).to be_rails_project
  end

  it "wraps without Rails when Rails is absent" do
    value = described_class.new(configuration: tmp_config(@root)).wrap_reloader { :ok }

    expect(value).to eq(:ok)
  end
end
