# frozen_string_literal: true

RSpec.describe Kaisoku::Evaluator::Report do
  it "renders replay reports" do
    report = described_class.new([replay_result]).render

    expect(report).to include("Safety violations : 1")
    expect(report).to include("Selection ratio   : 20.0%")
    expect(report).to include("Reduction ratio   : 80.0%")
    expect(report).to include("Precision         : 50.0%")
    expect(report).to include("APFD              : 0.75")
    expect(report).to include("E2E time ratio    : 20.0%")
  end

  it "exposes evaluation reports as structured data" do
    payload = described_class.new([replay_result]).to_h

    expect(payload[:safety_violations]).to eq(1)
    expect(payload[:selection_ratio]).to eq(0.2)
    expect(payload[:reduction_ratio]).to eq(0.8)
    expect(payload[:commits].first[:changed_files]).to eq(["lib/user.rb"])
  end

  it "is unsafe when any violation is present" do
    expect(described_class.new([replay_result])).not_to be_safe
    expect(described_class.new([])).to be_safe
  end

  def replay_result
    Kaisoku::Evaluator::Replay::Result.new(
      commit: "abc",
      full_status: 1,
      selected_status: 0,
      full_time: 10.0,
      selected_time: 2.0,
      fallback: true,
      safety_violations: ["rspec:spec/user_spec.rb[User]"],
      precision: 0.5,
      apfd: 0.75,
      changed_files: ["lib/user.rb"],
      selected_count: 2,
      total_count: 10
    )
  end
end
