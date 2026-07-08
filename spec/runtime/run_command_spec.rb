# frozen_string_literal: true

RSpec.describe Kaisoku::Commands::RunCommand do
  it 'marks predictive selection as unsafe' do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(
      adapter: 'rspec',
      identifier: 'spec/user_spec.rb[file]',
      file: 'spec/user_spec.rb',
      last_status: 'failed',
      last_failed_at: 10
    )
    map.upsert_entity(entity)

    command = described_class.new(
      [],
      {
        adapter: 'rspec',
        project_root: @root,
        map_path: File.join(@root, '.kaisoku', 'map.db'),
        all: false,
        failed: false,
        predictive: true,
        reporter: 'console',
        workers: 1
      }
    )
    selection = command.send(:build_run_selection, [], [entity])

    expect(selection).not_to be_safe
    expect(selection.entities.map(&:id)).to eq([entity.id])
    expect(selection.warnings.join).to include('unsafe')
  end

  it 'selects previous failures' do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    failed = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/user_spec.rb[User]', file: 'spec/user_spec.rb',
                                 last_status: 'failed')
    passed = Kaisoku::Entity.new(adapter: 'rspec', identifier: 'spec/other_spec.rb[Other]', file: 'spec/other_spec.rb',
                                 last_status: 'passed')
    map.upsert_entity(failed)
    map.upsert_entity(passed)

    command = described_class.new([], adapter: 'rspec', project_root: @root, map_path: config.map_path, failed: true)
    selection = command.send(:build_run_selection, [], [failed, passed])

    expect(selection.entities.map(&:id)).to eq([failed.id])
  end
end
