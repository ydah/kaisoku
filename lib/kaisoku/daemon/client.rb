# frozen_string_literal: true

require 'socket'
require 'msgpack'

module Kaisoku
  module Daemon
    class Client
      def initialize(socket_path:)
        @socket_path = socket_path
      end

      def request(argv)
        UNIXSocket.open(@socket_path) do |socket|
          socket.write(MessagePack.pack('argv' => argv))
          socket.close_write
          MessagePack.unpack(socket.read)
        end
      end
    end
  end
end
