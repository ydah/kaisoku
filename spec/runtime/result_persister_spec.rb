# frozen_string_literal: true

RSpec.describe Kaisoku::Scheduler::ResultPersister do
  it 'persists runtime metadata and dependencies' do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    source = write_file(@root, 'lib/user.rb', "class User\nend\n")
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[User]', file: 'spec/user_spec.rb')
    result = Kaisoku::EntityResult.new(
      entity: entity,
      payload: { status: 'passed', duration_ms: 12 },
      dependencies: { 'lib/user.rb' => Kaisoku::Checksum.new.digest(source) },
      collection_skipped: false
    )

    payload = described_class.new(test_map: map).persist([result])

    expect(payload[entity.id][:status]).to eq('passed')
    expect(map.dependencies_for(entity)).to include('lib/user.rb')
  end

  it 'increments failure counts for failed results' do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[User]', file: 'spec/user_spec.rb',
                                 failure_count: 1)
    result = Kaisoku::EntityResult.new(entity: entity, payload: { status: 'failed' }, dependencies: {},
                                       collection_skipped: true)

    described_class.new(test_map: map).persist([result])

    expect(map.all_entities.first.failure_count).to eq(2)
  end
end
