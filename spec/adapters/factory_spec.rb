# frozen_string_literal: true

RSpec.describe Kaisoku::Adapters::Factory do
  it 'builds known adapters' do
    config = tmp_config(@root)

    expect(described_class.build('rspec', configuration: config)).to be_a(Kaisoku::Adapters::RSpecAdapter)
    expect(described_class.build('minitest', configuration: tmp_config(@root, adapter: 'minitest'))).to be_a(Kaisoku::Adapters::MinitestAdapter)
  end

  it 'rejects unknown adapters' do
    expect { described_class.build('unknown', configuration: tmp_config(@root)) }.to raise_error(Kaisoku::Error)
  end
end
