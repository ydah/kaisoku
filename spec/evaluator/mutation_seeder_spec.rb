# frozen_string_literal: true

RSpec.describe Kaisoku::Evaluator::MutationSeeder do
  it "generates simple mutation candidates" do
    seeder = described_class.new(paths: [], command: "true")
    mutations = seeder.mutations_for_source("user.rb", "active = true\nmissing = nil\n")

    expect(mutations.map(&:replacement)).to include("false")
  end

  it "limits generated mutation reports" do
    seeder = described_class.new(paths: ["missing"], command: "true", limit: 1)

    expect(seeder.report).to eq("Mutation score: 0/0")
  end
end
