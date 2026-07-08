# frozen_string_literal: true

require 'json'
require 'stringio'

RSpec.describe Kaisoku::LSP::Server do
  it 'responds to initialize and save diagnostics' do
    output = StringIO.new
    input = lsp_input(
      { jsonrpc: '2.0', id: 1, method: 'initialize', params: {} },
      {
        jsonrpc: '2.0',
        method: 'textDocument/didSave',
        params: { textDocument: { uri: "file://#{File.join(@root, 'lib/user.rb')}" } }
      }
    )

    described_class.new(configuration: tmp_config(@root),
                        io: Kaisoku::LSP::MessageIO.new(input: input, output: output)).start

    expect(output.string).to include('textDocumentSync')
    expect(output.string).to include('publishDiagnostics')
  end

  it 'responds with code lenses' do
    output = StringIO.new
    input = lsp_input(
      { jsonrpc: '2.0', id: 1, method: 'initialize', params: {} },
      {
        jsonrpc: '2.0',
        id: 2,
        method: 'textDocument/codeLens',
        params: { textDocument: { uri: "file://#{File.join(@root, 'lib/user.rb')}" } }
      }
    )

    described_class.new(configuration: tmp_config(@root),
                        io: Kaisoku::LSP::MessageIO.new(input: input, output: output)).start

    expect(output.string).to include('codeLensProvider')
    expect(output.string).to include('Kaisoku: 0 selected test entities')
  end

  it 'decodes file URIs' do
    server = described_class.new(configuration: tmp_config(@root))

    expect(server.send(:uri_to_path, 'file:///tmp/a%20b.rb')).to eq('/tmp/a b.rb')
  end

  def lsp_input(*messages)
    StringIO.new(messages.map do |message|
      json = JSON.generate(message)
      "Content-Length: #{json.bytesize}\r\n\r\n#{json}"
    end.join)
  end
end
