# frozen_string_literal: true

RSpec.describe Kaisoku::Preload::FallbackRunner do
  it 'disables preload after preload failure and falls back cold' do
    server = Kaisoku::Preload::Server.new(configuration: tmp_config(@root))
    def server.run
      raise Kaisoku::Error, 'boot exploded'
    end

    result = described_class.new(preload_server: server).run { :cold }

    expect(result).to eq(:cold)
    expect(server).to be_disabled
    expect(server.disabled_reason).to include('preload failed')
  end

  it 'disables preload when a boot-like error differs from cold execution' do
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[User]', file: 'spec/user_spec.rb')
    preload = [
      Kaisoku::EntityResult.new(
        entity: entity,
        payload: { status: 'failed' },
        dependencies: {},
        collection_skipped: true,
        error: 'NameError: uninitialized constant User'
      )
    ]
    cold = [
      Kaisoku::EntityResult.new(entity: entity, payload: { status: 'passed' }, dependencies: {},
                                collection_skipped: true)
    ]
    server = KaisokuSpecHelpers::FakePreloadServer.new(preload)

    result = described_class.new(preload_server: server).run { cold }

    expect(result).to eq(cold)
    expect(server.disabled_reason).to eq('preload result differed from cold run')
  end

  it 'keeps preload enabled when suspicious results match cold results' do
    entity = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[User]', file: 'spec/user_spec.rb')
    result = [
      Kaisoku::EntityResult.new(
        entity: entity,
        payload: { status: 'failed' },
        dependencies: {},
        collection_skipped: true,
        error: 'LoadError: missing'
      )
    ]
    server = KaisokuSpecHelpers::FakePreloadServer.new(result)

    expect(described_class.new(preload_server: server).run { result }).to eq(result)
    expect(server.disabled_reason).to be_nil
  end
end
