# frozen_string_literal: true

module Kaisoku
  module Commands
    class DaemonCommand
      def initialize(argv, options)
        @argv = argv
        @options = options
        @context = RuntimeContext.new(options)
      end

      def call
        subcommand = @argv.shift
        socket_path = @options[:socket_path] || Daemon::SocketPath.default(@context.configuration)
        return Daemon::Server.new(socket_path: socket_path).start if subcommand == "start"
        return request(socket_path) if subcommand == "request"

        warn "usage: kaisoku daemon start|request [--socket PATH]"
        1
      end

      private

      def request(socket_path)
        response = Daemon::Client.new(socket_path: socket_path).request(@argv)
        warn response["error"] if response["error"]
        response.fetch("status", 1)
      end
    end
  end
end
