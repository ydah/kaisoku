# frozen_string_literal: true

RSpec.describe Kaisoku::TestMap do
  it 'stores entities and maps changed files back to affected tests' do
    config = tmp_config(@root)
    map = described_class.new(configuration: config)
    source = write_file(@root, 'lib/user.rb', "class User\nend\n")
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[file]', file: 'spec/user_spec.rb')

    map.replace_dependencies(entity, { 'lib/user.rb' => Kaisoku::Checksum.new.digest(source) })

    expect(map.entities_for_changed_files(['lib/user.rb']).map(&:id)).to eq([entity.id])
    expect(map.known_file?('lib/user.rb')).to be(true)
  end

  it 'exports and imports dependency maps' do
    config = tmp_config(@root)
    source = write_file(@root, 'lib/user.rb', "class User\nend\n")
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[User]', file: 'spec/user_spec.rb')
    original = described_class.new(configuration: config)
    original.replace_dependencies(entity, { 'lib/user.rb' => Kaisoku::Checksum.new.digest(source) })

    imported = described_class.new(
      configuration: Kaisoku::Configuration.new(project_root: @root,
                                                map_path: File.join(
                                                  @root, '.kaisoku', 'imported.db'
                                                ))
    )
    imported.import_json(original.export_json)

    expect(imported.entities_for_changed_files(['lib/user.rb']).map(&:id)).to eq([entity.id])
  end

  it 'reports hot files from the dependency map' do
    config = tmp_config(@root)
    source = write_file(@root, 'lib/shared.rb', "module Shared\nend\n")
    map = described_class.new(configuration: config)
    first = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/a_spec.rb[A]', file: 'spec/a_spec.rb')
    second = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/b_spec.rb[B]', file: 'spec/b_spec.rb')

    [first, second].each do |entity|
      map.replace_dependencies(entity, { 'lib/shared.rb' => Kaisoku::Checksum.new.digest(source) })
    end

    expect(map.hot_files(threshold: 2, adapter: 'rspec')).to eq([{ file: 'lib/shared.rb', entity_count: 2 }])
  end

  it 'counts dependency entities by adapter' do
    config = tmp_config(@root)
    source = write_file(@root, 'lib/shared.rb', "module Shared\nend\n")
    map = described_class.new(configuration: config)
    rspec = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/a_spec.rb[A]', file: 'spec/a_spec.rb')
    minitest = Kaisoku::Entity.new(adapter: 'minitest', identifier: 'test/a_test.rb[A]', file: 'test/a_test.rb')

    [rspec, minitest].each { |entity| map.replace_dependencies(entity, { 'lib/shared.rb' => Kaisoku::Checksum.new.digest(source) }) }

    expect(map.dependency_entity_count('lib/shared.rb')).to eq(2)
    expect(map.dependency_entity_count('lib/shared.rb', adapter: 'rspec')).to eq(1)
  end

  it 'reports map stats and healthy metadata' do
    map = described_class.new(configuration: tmp_config(@root, adapter: 'rspec'))

    expect(map.stats[:adapter]).to eq('rspec')
    expect(map.stats[:schema_version]).to eq(Kaisoku::TestMap::SCHEMA_VERSION)
    expect(map.health_warnings).to eq([])
  end
end
