# frozen_string_literal: true

RSpec.describe Kaisoku::Watcher do
  it 'detects changed files with the polling watcher' do
    config = tmp_config(@root)
    write_file(@root, 'lib/user.rb', "class User\nend\n")
    watcher = described_class.new(configuration: config, paths: ['lib'])
    before = watcher.snapshot
    sleep 0.01
    write_file(@root, 'lib/user.rb', "class User\n  def name = 'Ada'\nend\n")
    after = watcher.snapshot

    expect(watcher.changed_paths(before, after)).to eq(['lib/user.rb'])
  end

  it 'ignores .kaisoku files' do
    config = tmp_config(@root)
    write_file(@root, '.kaisoku/map.db', 'data')

    expect(described_class.new(configuration: config, paths: ['.']).snapshot.keys).not_to include('.kaisoku/map.db')
  end
end
