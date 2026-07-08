# frozen_string_literal: true

RSpec.describe Kaisoku::Selector do
  it 'selects dependent tests when a known dependency changes' do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    source = write_file(@root, 'lib/user.rb', "class User\nend\n")
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[file]', file: 'spec/user_spec.rb')
    map.replace_dependencies(entity, { 'lib/user.rb' => Kaisoku::Checksum.new.digest(source) })
    write_file(@root, 'lib/user.rb', "class User\n  def name = 'Ada'\nend\n")

    selection = described_class.new(test_map: map, configuration: config).select(
      changed_paths: ['lib/user.rb'],
      all_entities: [entity]
    )

    expect(selection).not_to be_fallback
    expect(selection.entities.map(&:id)).to eq([entity.id])
  end

  it 'ignores known files when the smart checksum is unchanged' do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    source = write_file(@root, 'lib/user.rb', "# old\nclass User\nend\n")
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[file]', file: 'spec/user_spec.rb')
    map.replace_dependencies(entity, { 'lib/user.rb' => Kaisoku::Checksum.new.digest(source) })
    write_file(@root, 'lib/user.rb', "# new\nclass User\nend\n")

    selection = described_class.new(test_map: map, configuration: config).select(
      changed_paths: ['lib/user.rb'],
      all_entities: [entity]
    )

    expect(selection.entities).to be_empty
    expect(selection.ignored_files).to eq(['lib/user.rb'])
  end

  it 'falls back to all tests for unknown files' do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[file]', file: 'spec/user_spec.rb')
    map.upsert_entity(entity)

    selection = described_class.new(test_map: map, configuration: config).select(
      changed_paths: ['lib/unknown.rb'],
      all_entities: [entity]
    )

    expect(selection).to be_fallback
    expect(selection.reason).to include('unknown changed file')
  end

  it 'falls back to all tests for boot-impact files' do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[file]', file: 'spec/user_spec.rb')
    map.upsert_entity(entity)

    selection = described_class.new(test_map: map, configuration: config).select(
      changed_paths: ['config/routes.rb'],
      all_entities: [entity]
    )

    expect(selection).to be_fallback
    expect(selection.reason).to include('boot-impact')
  end

  it 'marks map-invalidating files for invalidation' do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[file]', file: 'spec/user_spec.rb')
    map.upsert_entity(entity)

    selection = described_class.new(test_map: map, configuration: config).select(
      changed_paths: ['Gemfile.lock'],
      all_entities: [entity]
    )

    expect(selection).to be_fallback
    expect(selection.invalidate_map).to be(true)
  end

  it 'directly selects changed test files' do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[file]', file: 'spec/user_spec.rb')
    map.upsert_entity(entity)

    selection = described_class.new(test_map: map, configuration: config).select(
      changed_paths: ['spec/user_spec.rb'],
      all_entities: [entity]
    )

    expect(selection.entities.map(&:id)).to eq([entity.id])
  end

  it 'uses method-level dependencies for hot changed Ruby methods' do
    config = tmp_config(@root, method_level_threshold: 1)
    path = write_file(@root, 'lib/user.rb', "class User\n  def a = 1\n  def b = 2\nend\n")
    checksums = Kaisoku::MethodMap.new(configuration: config).checksums('lib/user.rb')
    map = Kaisoku::TestMap.new(configuration: config)
    entity_a = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/a_spec.rb[A]', file: 'spec/a_spec.rb')
    entity_b = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/b_spec.rb[B]', file: 'spec/b_spec.rb')
    map.replace_dependencies(entity_a,
                             { 'lib/user.rb' => Kaisoku::Checksum.new.digest(path),
                               'lib/user.rb#a' => checksums['lib/user.rb#a'] })
    map.replace_dependencies(entity_b,
                             { 'lib/user.rb' => Kaisoku::Checksum.new.digest(path),
                               'lib/user.rb#b' => checksums['lib/user.rb#b'] })
    write_file(@root, 'lib/user.rb', "class User\n  def a = 10\n  def b = 2\nend\n")

    selection = described_class.new(test_map: map, configuration: config).select(
      changed_paths: ['lib/user.rb'],
      all_entities: [entity_a, entity_b]
    )

    expect(selection.entities.map(&:id)).to eq([entity_a.id])
  end

  it 'uses file-level dependencies below the HyRTS method threshold' do
    config = tmp_config(@root, method_level_threshold: 3)
    path = write_file(@root, 'lib/user.rb', "class User\n  def a = 1\n  def b = 2\nend\n")
    checksums = Kaisoku::MethodMap.new(configuration: config).checksums('lib/user.rb')
    map = Kaisoku::TestMap.new(configuration: config)
    entity_a = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/a_spec.rb[A]', file: 'spec/a_spec.rb')
    entity_b = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/b_spec.rb[B]', file: 'spec/b_spec.rb')
    map.replace_dependencies(entity_a,
                             { 'lib/user.rb' => Kaisoku::Checksum.new.digest(path),
                               'lib/user.rb#a' => checksums['lib/user.rb#a'] })
    map.replace_dependencies(entity_b,
                             { 'lib/user.rb' => Kaisoku::Checksum.new.digest(path),
                               'lib/user.rb#b' => checksums['lib/user.rb#b'] })
    write_file(@root, 'lib/user.rb', "class User\n  def a = 10\n  def b = 2\nend\n")

    selection = described_class.new(test_map: map, configuration: config).select(
      changed_paths: ['lib/user.rb'],
      all_entities: [entity_a, entity_b]
    )

    expect(selection.entities.map(&:id)).to contain_exactly(entity_a.id, entity_b.id)
  end

  it 'adds conventional tests when dynamic dependencies miss them' do
    config = tmp_config(@root)
    source = write_file(@root, 'lib/user.rb', "class User\nend\n")
    write_file(@root, 'spec/user_spec.rb', "RSpec.describe User do\nend\n")
    mapped = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/other_spec.rb[Other]', file: 'spec/other_spec.rb')
    conventional = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[User]',
                                       file: 'spec/user_spec.rb')
    map = Kaisoku::TestMap.new(configuration: config)
    map.replace_dependencies(mapped, { 'lib/user.rb' => Kaisoku::Checksum.new.digest(source) })
    write_file(@root, 'lib/user.rb', "class User\n  def name = 'Ada'\nend\n")

    selection = described_class.new(test_map: map, configuration: config).select(
      changed_paths: ['lib/user.rb'],
      all_entities: [mapped, conventional]
    )

    expect(selection.entities.map(&:id)).to contain_exactly(mapped.id, conventional.id)
    expect(selection.reason).to include('conventional test entities')
  end

  it 'narrows Rails schema changes to DB-dependent mapped tests' do
    config = tmp_config(@root)
    write_file(@root, 'config/application.rb', "module TestApp\nend\n")
    model = write_file(@root, 'app/models/user.rb', "class User\nend\n")
    db_entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/models/user_spec.rb[User]',
                                    file: 'spec/models/user_spec.rb')
    other_entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/lib/foo_spec.rb[Foo]',
                                       file: 'spec/lib/foo_spec.rb')
    map = Kaisoku::TestMap.new(configuration: config)
    map.replace_dependencies(db_entity, { 'app/models/user.rb' => Kaisoku::Checksum.new.digest(model) })
    map.upsert_entity(other_entity)

    selection = described_class.new(test_map: map, configuration: config).select(
      changed_paths: ['db/schema.rb'],
      all_entities: [db_entity, other_entity]
    )

    expect(selection.entities.map(&:id)).to eq([db_entity.id])
  end
end
