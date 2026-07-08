# frozen_string_literal: true

RSpec.describe Kaisoku::Entity do
  it "normalizes leading current-directory markers" do
    entity = described_class.new(adapter: :rspec, identifier: "id", file: "./spec/user_spec.rb")

    expect(entity.file).to eq("spec/user_spec.rb")
    expect(entity.id).to eq("rspec:id")
  end

  it "keeps runtime metadata immutable by returning a new entity" do
    entity = described_class.new(adapter: "rspec", identifier: "id", file: "spec/user_spec.rb")
    runtime = entity.with_runtime(last_status: "failed", failure_count: 2)

    expect(entity.last_status).to be_nil
    expect(runtime.last_status).to eq("failed")
    expect(runtime.failure_count).to eq(2)
  end

  it "compares entities by stable id" do
    first = described_class.new(adapter: "rspec", identifier: "id", file: "a.rb")
    second = described_class.new(adapter: "rspec", identifier: "id", file: "b.rb")

    expect(first.eql?(second)).to be(true)
    expect([first, second].uniq.length).to eq(1)
  end
end
