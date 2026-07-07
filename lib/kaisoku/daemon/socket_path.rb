# frozen_string_literal: true

module Kaisoku
  module Daemon
    module SocketPath
      module_function

      def default(configuration)
        File.join(configuration.project_root, ".kaisoku", "daemon.sock")
      end
    end
  end
end
