# frozen_string_literal: true

RSpec.describe Kaisoku::Preload::Daemon do
  it 'handles preload daemon refresh requests' do
    server = Kaisoku::Preload::Server.new(configuration: tmp_config(@root))
    daemon = described_class.new(socket_path: '/tmp/unused', server: server)
    socket = KaisokuSpecHelpers::FakeSocket.new(MessagePack.pack('command' => 'refresh',
                                                                 'changed_paths' => ['config/routes.rb']))

    daemon.send(:handle, socket)
    response = MessagePack.unpack(socket.output)

    expect(response['ok']).to be(true)
    expect(response['refreshed']).to be(true)
  end

  it 'reports status requests' do
    server = Kaisoku::Preload::Server.new(configuration: tmp_config(@root))
    daemon = described_class.new(socket_path: '/tmp/unused', server: server)
    socket = KaisokuSpecHelpers::FakeSocket.new(MessagePack.pack('command' => 'status'))

    daemon.send(:handle, socket)
    response = MessagePack.unpack(socket.output)

    expect(response['ok']).to be(true)
    expect(response['status']['generation']).to be >= 1
  end
end
