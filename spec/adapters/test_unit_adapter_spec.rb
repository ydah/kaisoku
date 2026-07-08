# frozen_string_literal: true

RSpec.describe Kaisoku::Adapters::TestUnitAdapter do
  it 'discovers test-unit classes' do
    write_file(@root, 'test/user_test.rb', "class UserTest < Test::Unit::TestCase\nend\n")

    entity = described_class.new(configuration: tmp_config(@root, adapter: 'test-unit')).discover.first

    expect(entity.identifier).to eq('test/user_test.rb[UserTest]')
  end

  it 'falls back to file entities for generic test files' do
    write_file(@root, 'test/user_test.rb', "class UserTest\nend\n")

    entity = described_class.new(configuration: tmp_config(@root, adapter: 'test-unit')).discover.first

    expect(entity.adapter).to eq('test-unit')
    expect(entity.identifier).to eq('test/user_test.rb[file]')
  end
end
