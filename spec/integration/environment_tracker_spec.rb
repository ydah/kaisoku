# frozen_string_literal: true

RSpec.describe Kaisoku::EnvironmentTracker do
  it "tracks environment changes as meta dependencies" do
    tracker = described_class.new(env: { "A" => "1" })

    expect(tracker.dependency.first).to eq("__ENV__")
  end

  it "detects changed environment values" do
    env = { "A" => "1" }
    tracker = described_class.new(env: env)

    env["A"] = "2"

    expect(tracker).to be_changed
  end
end
