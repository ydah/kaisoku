# frozen_string_literal: true

module Kaisoku
  module Commands
    class PreloadCommand
      def initialize(argv, options)
        @argv = argv
        @options = options
        @context = RuntimeContext.new(options)
      end

      def call
        subcommand = @argv.shift
        return start if subcommand == "start"
        return request("status") if subcommand == "status"
        return request("refresh", "changed_paths" => @argv) if subcommand == "refresh"

        warn "usage: kaisoku preload start|status|refresh [paths]"
        1
      end

      private

      def start
        server = Preload::Server.new(configuration: @context.configuration)
        Preload::Daemon.new(socket_path: socket_path, server: server).start
      end

      def request(command, payload = {})
        response = Preload::Client.new(socket_path: socket_path).request(command, payload)
        puts response
        response["ok"] ? 0 : 1
      end

      def socket_path
        @options[:socket_path] || Preload::SocketPath.default(@context.configuration)
      end
    end
  end
end
