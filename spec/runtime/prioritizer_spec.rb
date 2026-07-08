# frozen_string_literal: true

RSpec.describe Kaisoku::Prioritizer do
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

    expect(described_class.new.order([slow, fast, failed, flaky]).map(&:identifier)).to eq(%w[failed flaky fast slow])
  end

  it "keeps stable ordering for equal priority entities" do
    first = Kaisoku::Entity.new(adapter: "rspec", identifier: "a", file: "spec/a_spec.rb")
    second = Kaisoku::Entity.new(adapter: "rspec", identifier: "b", file: "spec/b_spec.rb")

    expect(described_class.new.order([first, second]).map(&:identifier)).to eq(%w[a b])
  end
end
