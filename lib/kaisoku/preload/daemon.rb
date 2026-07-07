# frozen_string_literal: true

require "fileutils"
require "msgpack"
require "socket"

module Kaisoku
  module Preload
    class Daemon
      def initialize(socket_path:, server:)
        @socket_path = socket_path
        @server = server
      end

      def start
        FileUtils.mkdir_p(File.dirname(@socket_path))
        File.unlink(@socket_path) if File.exist?(@socket_path)
        UNIXServer.open(@socket_path) { |socket| loop { handle(socket.accept) } }
      ensure
        File.unlink(@socket_path) if @socket_path && File.socket?(@socket_path)
      end

      private

      def handle(socket)
        request = MessagePack.unpack(socket.read)
        response = dispatch(request)
        socket.write(MessagePack.pack(response))
      rescue StandardError => error
        socket.write(MessagePack.pack("ok" => false, "error" => "#{error.class}: #{error.message}"))
      ensure
        socket.close
      end

      def dispatch(request)
        case request["command"]
        when "status"
          { "ok" => true, "status" => @server.status }
        when "refresh"
          changed = Array(request["changed_paths"])
          { "ok" => true, "refreshed" => @server.refresh_if_needed(changed), "status" => @server.status }
        else
          { "ok" => false, "error" => "unknown preload command" }
        end
      end
    end
  end
end
