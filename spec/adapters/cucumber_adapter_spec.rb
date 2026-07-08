# frozen_string_literal: true

RSpec.describe Kaisoku::Adapters::CucumberAdapter do
  it 'discovers cucumber scenarios' do
    write_file(@root, 'features/user.feature', "Feature: user\n  Scenario: signs in\n")

    entity = described_class.new(configuration: tmp_config(@root, adapter: 'cucumber')).discover.first

    expect(entity.identifier).to eq('features/user.feature[signs in]')
  end

  it 'discovers scenario outlines' do
    write_file(@root, 'features/user.feature', "Feature: user\n  Scenario Outline: signs in\n")

    entity = described_class.new(configuration: tmp_config(@root, adapter: 'cucumber')).discover.first

    expect(entity.identifier).to eq('features/user.feature[signs in]')
  end

  it 'uses in-process Cucumber execution when the CLI API is available' do
    write_file(@root, 'features/user.feature', "Feature: user\n  Scenario: signs in\n")
    cli = Class.new do
      def self.execute(args, output, _error)
        output << args.first
        0
      end
    end
    stub_const('Cucumber::Cli::Main', cli)
    adapter = described_class.new(configuration: tmp_config(@root, adapter: 'cucumber'))
    events = []

    adapter.run([adapter.discover.first], reporter: nil) { |event, _entity, payload| events << [event, payload] }

    expect(events.last.last[:status]).to eq('passed')
  end

  it 'builds line-target execution paths' do
    adapter = described_class.new(configuration: tmp_config(@root, adapter: 'cucumber'))
    entity = Kaisoku::Entity.new(adapter: 'cucumber', identifier: 'features/user.feature[signs in]',
                                 file: 'features/user.feature', line: 7)

    expect(adapter.send(:execution_target, entity)).to end_with('features/user.feature:7')
  end
end
