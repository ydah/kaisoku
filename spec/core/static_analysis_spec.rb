# frozen_string_literal: true

RSpec.describe Kaisoku::StaticAnalysis::Analyzer do
  it 'infers require_relative dependencies for tests' do
    write_file(@root, 'lib/user.rb', "class User\nend\n")
    write_file(@root, 'spec/user_spec.rb', "require_relative '../lib/user'\n")

    deps = described_class.new(configuration: tmp_config(@root)).inferred_dependencies_for_test('spec/user_spec.rb')

    expect(deps).to include('lib/user.rb')
  end

  it 'infers constant dependencies by app naming convention' do
    write_file(@root, 'app/user.rb', "class User\nend\n")
    write_file(@root, 'spec/user_spec.rb', "RSpec.describe User do\nend\n")

    deps = described_class.new(configuration: tmp_config(@root)).inferred_dependencies_for_test('spec/user_spec.rb')

    expect(deps).to include('app/user.rb')
  end

  it 'finds conventional test files for app and lib paths' do
    write_file(@root, 'spec/models/user_spec.rb', "RSpec.describe 'user'\n")
    write_file(@root, 'test/models/user_test.rb', "class UserTest\nend\n")

    tests = described_class.new(configuration: tmp_config(@root)).conventional_tests_for('app/models/user.rb')

    expect(tests).to contain_exactly('spec/models/user_spec.rb', 'test/models/user_test.rb')
  end
end
