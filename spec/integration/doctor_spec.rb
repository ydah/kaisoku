# frozen_string_literal: true

RSpec.describe Kaisoku::Doctor do
  it 'reports map statistics and warnings' do
    map = Kaisoku::TestMap.new(configuration: tmp_config(@root))

    report = described_class.new(test_map: map).report

    expect(report).to include('Kaisoku doctor')
    expect(report).to include('warnings: none')
  end

  it 'reports disabled preload state' do
    server = Kaisoku::Preload::Server.new(configuration: tmp_config(@root))
    server.disable!('manual')

    report = described_class.new(test_map: Kaisoku::TestMap.new(configuration: tmp_config(@root)),
                                 preload_server: server).report

    expect(report).to include('disabled=manual')
  end
end
