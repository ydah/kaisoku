# frozen_string_literal: true

module Kaisoku
  module Preload
    module SocketPath
      module_function

      def default(configuration)
        File.join(configuration.project_root, ".kaisoku", "preload.sock")
      end
    end
  end
end
