# frozen_string_literal: true

require 'msgpack'
require 'socket'

module Kaisoku
  module Preload
    class Client
      def initialize(socket_path:)
        @socket_path = socket_path
      end

      def request(command, payload = {})
        UNIXSocket.open(@socket_path) do |socket|
          socket.write(MessagePack.pack(payload.merge('command' => command)))
          socket.close_write
          MessagePack.unpack(socket.read)
        end
      end
    end
  end
end
