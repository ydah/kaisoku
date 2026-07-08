# frozen_string_literal: true

require "json"
require "stringio"

RSpec.describe "reporters" do
  it "reports JSON results" do
    output = StringIO.new
    selection = Kaisoku::Selection.new(entities: [], reason: "test")
    results = { "rspec:spec/user_spec.rb[user]" => { status: "failed", duration_ms: 12, error: "boom" } }

    Kaisoku::Reporters::JSON.new(output: output).tap do |reporter|
      reporter.selection(selection, selected_count: 1, total_count: 2)
      reporter.results(results)
    end

    payload = JSON.parse(output.string)
    expect(payload.dig("selection", "selected")).to eq(1)
    expect(payload.dig("results", "rspec:spec/user_spec.rb[user]", "status")).to eq("failed")
  end

  it "reports JUnit failures" do
    output = StringIO.new

    Kaisoku::Reporters::JUnit.new(output: output).tap do |reporter|
      reporter.selection(Kaisoku::Selection.new(entities: [], reason: "test"), selected_count: 1, total_count: 2)
      reporter.results("rspec:spec/user_spec.rb[user]" => { status: "failed", duration_ms: 12, error: "boom" })
    end

    expect(output.string).to include("<failure")
  end

  it "prints console selection safety" do
    output = StringIO.new
    selection = Kaisoku::Selection.new(entities: [], reason: "predictive", safe: false)

    Kaisoku::Reporters::Console.new(output: output).selection(selection, selected_count: 1, total_count: 3)

    expect(output.string).to include("[unsafe]")
  end
end
