# frozen_string_literal: true

require 'json'

RSpec.describe Kaisoku::Evaluator::CommandResult do
  it 'extracts executed and failed ids from JSON output' do
    output = JSON.pretty_generate(
      selection: { selected: 1, total: 2, fallback: false },
      results: { 't1' => { status: 'failed' }, 't2' => { status: 'passed' } }
    )
    result = described_class.new(output: output, status: 1, time: 0.1)

    expect(result.executed_ids).to contain_exactly('t1', 't2')
    expect(result.failed_ids).to eq(['t1'])
    expect(result.selected_count).to eq(1)
    expect(result.total_count).to eq(2)
  end

  it 'tolerates non-JSON command output' do
    result = described_class.new(output: 'boom', status: 1, time: 0.1)

    expect(result.executed_ids).to eq([])
    expect(result).not_to be_fallback
  end
end
