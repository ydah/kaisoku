# frozen_string_literal: true

RSpec.describe Kaisoku::Evaluator::Metrics do
  it 'calculates selection and reduction ratios' do
    expect(described_class.selection_ratio(selected_count: 2, total_count: 4)).to eq(0.5)
    expect(described_class.reduction_ratio(selected_count: 1, total_count: 4)).to eq(0.75)
  end

  it 'returns zero selection ratio for empty suites' do
    expect(described_class.selection_ratio(selected_count: 1, total_count: 0)).to eq(0.0)
  end

  it 'calculates safety violations' do
    expect(described_class.safety_violations(full_failures: %w[t1 t2], selected_ids: %w[t1])).to eq(['t2'])
  end

  it 'calculates precision' do
    expect(described_class.precision(selected_ids: %w[t1 t2], relevant_ids: %w[t2])).to eq(0.5)
    expect(described_class.precision(selected_ids: [], relevant_ids: %w[t2])).to eq(1.0)
  end

  it 'calculates APFD' do
    order = %w[t1 t2 t3]

    expect(described_class.apfd(order: order, fault_detectors: { f1: 't2', f2: 't3' })).to be_within(0.001).of(0.333)
  end
end
