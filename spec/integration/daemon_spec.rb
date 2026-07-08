# frozen_string_literal: true

RSpec.describe Kaisoku::Daemon::Server do
  it 'serves daemon requests over MessagePack RPC' do
    cli = Class.new do
      def initialize(argv)
        @argv = argv
      end

      def call
        @argv == ['eval'] ? 0 : 1
      end
    end
    socket = KaisokuSpecHelpers::FakeSocket.new(MessagePack.pack('argv' => ['eval']))
    server = described_class.new(socket_path: '/tmp/unused', cli_factory: ->(argv) { cli.new(argv) })

    server.send(:handle, socket)

    expect(MessagePack.unpack(socket.output)['status']).to eq(0)
  end

  it 'serializes daemon errors' do
    socket = KaisokuSpecHelpers::FakeSocket.new('invalid')
    server = described_class.new(socket_path: '/tmp/unused', cli_factory: ->(_argv) { raise 'boom' })

    server.send(:handle, socket)

    response = MessagePack.unpack(socket.output)
    expect(response['status']).to eq(1)
    expect(response['error']).to include('MalformedFormatError')
  end
end
