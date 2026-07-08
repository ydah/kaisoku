# frozen_string_literal: true

RSpec.describe Kaisoku::HybridPolicy do
  it 'enables method-level selection when dependency fanout reaches the threshold' do
    config = tmp_config(@root, method_level_threshold: 2)
    source = write_file(@root, 'lib/user.rb', "class User\nend\n")
    map = Kaisoku::TestMap.new(configuration: config)
    2.times do |index|
      entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: "spec/#{index}_spec.rb[User]",
                                   file: "spec/#{index}_spec.rb")
      map.replace_dependencies(entity, { 'lib/user.rb' => Kaisoku::Checksum.new.digest(source) })
    end

    expect(described_class.new(test_map: map, configuration: config)).to be_method_level('lib/user.rb')
  end

  it 'keeps file-level selection below the threshold' do
    config = tmp_config(@root, method_level_threshold: 2)
    source = write_file(@root, 'lib/user.rb', "class User\nend\n")
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[User]', file: 'spec/user_spec.rb')
    map.replace_dependencies(entity, { 'lib/user.rb' => Kaisoku::Checksum.new.digest(source) })

    expect(described_class.new(test_map: map, configuration: config)).not_to be_method_level('lib/user.rb')
  end
end
