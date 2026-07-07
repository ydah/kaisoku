# frozen_string_literal: true

module Kaisoku
  module LSP
    class Server
      def initialize(configuration: Configuration.new, io: MessageIO.new)
        @configuration = configuration
        @io = io
      end

      def start
        while (message = @io.read)
          handle(message)
        end
      end

      private

      def handle(message)
        case message["method"]
        when "initialize"
          respond(message["id"], capabilities)
        when "shutdown"
          respond(message["id"], nil)
        when "textDocument/didSave"
          publish_diagnostics(message)
        end
      end

      def respond(id, result)
        @io.write(jsonrpc: "2.0", id: id, result: result)
      end

      def publish_diagnostics(message)
        uri = message.dig("params", "textDocument", "uri")
        selection = selection_for(uri_to_path(uri))
        @io.write(
          jsonrpc: "2.0",
          method: "textDocument/publishDiagnostics",
          params: { uri: uri, diagnostics: diagnostics(selection) }
        )
      end

      def selection_for(path)
        context = RuntimeContext.new(adapter: @configuration.adapter, project_root: @configuration.project_root)
        Selector.new(test_map: context.test_map, configuration: @configuration).select(
          changed_paths: [path],
          all_entities: context.adapter.discover
        )
      end

      def diagnostics(selection)
        [{
          severity: selection.safe? ? 3 : 2,
          source: "kaisoku",
          message: "selected #{selection.count} test entities: #{selection.reason}",
          range: {
            start: { line: 0, character: 0 },
            end: { line: 0, character: 0 }
          }
        }]
      end

      def capabilities
        { capabilities: { textDocumentSync: { save: true } } }
      end

      def uri_to_path(uri)
        return uri unless uri&.start_with?("file://")

        uri.sub("file://", "")
      end
    end
  end
end
