# frozen_string_literal: true

require "fileutils"
require "socket"
require "msgpack"

module Kaisoku
  module Daemon
    class Server
      def initialize(socket_path:, cli_factory: ->(argv) { CLI.new(argv) })
        @socket_path = socket_path
        @cli_factory = cli_factory
      end

      def start
        FileUtils.mkdir_p(File.dirname(@socket_path))
        File.unlink(@socket_path) if File.exist?(@socket_path)

        UNIXServer.open(@socket_path) do |server|
          loop { handle(server.accept) }
        end
      ensure
        File.unlink(@socket_path) if @socket_path && File.socket?(@socket_path)
      end

      private

      def handle(socket)
        request = MessagePack.unpack(socket.read)
        status = @cli_factory.call(Array(request["argv"])).call
        socket.write(MessagePack.pack("status" => status))
      rescue StandardError => error
        socket.write(MessagePack.pack("status" => 1, "error" => "#{error.class}: #{error.message}"))
      ensure
        socket.close
      end
    end
  end
end
