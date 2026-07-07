# frozen_string_literal: true

require "json"
require "stringio"

RSpec.describe "Kaisoku operations" do
  it "renders replay reports" do
    result = Kaisoku::Evaluator::Replay::Result.new(
      commit: "abc",
      full_status: 1,
      selected_status: 0,
      full_time: 10.0,
      selected_time: 2.0,
      fallback: true,
      safety_violations: ["rspec:spec/user_spec.rb[User]"],
      precision: 0.5,
      apfd: 0.75,
      selected_count: 2,
      total_count: 10
    )

    report = Kaisoku::Evaluator::Report.new([result]).render

    expect(report).to include("Safety violations : 1")
    expect(report).to include("Selection ratio   : 20.0%")
    expect(report).to include("Reduction ratio   : 80.0%")
    expect(report).to include("Precision         : 50.0%")
    expect(report).to include("APFD              : 0.75")
    expect(report).to include("E2E time ratio    : 20.0%")
  end

  it "generates simple mutation candidates" do
    seeder = Kaisoku::Evaluator::MutationSeeder.new(paths: [], command: "true")
    mutations = seeder.mutations_for_source("user.rb", "active = true\nmissing = nil\n")

    expect(mutations.map(&:replacement)).to include("false")
  end

  it "tracks preload server generations" do
    config = tmp_config(@root)
    server = Kaisoku::Preload::Server.new(configuration: config)
    generation = server.generation

    expect(server.refresh_if_needed(["config/routes.rb"])).to be(true)
    expect(server.generation).to be > generation
    expect(server.status[:last_restart_reason]).to include("config/routes.rb")
  end

  it "provides Rails-specific database naming" do
    integration = Kaisoku::Rails::Integration.new(configuration: tmp_config(@root))

    expect(integration.database_name("app_test", 2)).to eq("app_test_2")
    expect(integration.boot_impact_file?("db/schema.rb")).to be(true)
  end

  it "rewrites inline snapshot matcher arguments" do
    line = "expect(value).to match_inline_snapshot(\"old\")\n"

    expect(Kaisoku::Snapshot::Inline.replace_argument(line, '"new"')).to eq(
      "expect(value).to match_inline_snapshot(\"new\")\n"
    )
  end

  it "rewrites heredoc inline snapshots" do
    lines = [
      "expect(value).to match_inline_snapshot(<<~SNAPSHOT)\n",
      "  old\n",
      "SNAPSHOT\n"
    ]

    Kaisoku::Snapshot::Inline.replace_in_lines(lines, 0, "new\nvalue")

    expect(lines).to eq([
      "expect(value).to match_inline_snapshot(<<~SNAPSHOT)\n",
      "  new\n",
      "  value\n",
      "SNAPSHOT\n"
    ])
  end

  it "exports and imports test maps" do
    config = tmp_config(@root)
    source = write_file(@root, "lib/user.rb", "class User\nend\n")
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[User]", file: "spec/user_spec.rb")
    original = Kaisoku::TestMap.new(configuration: config)
    original.replace_dependencies(entity, { "lib/user.rb" => Kaisoku::Checksum.new.digest(source) })

    imported_path = File.join(@root, ".kaisoku", "imported.db")
    imported = Kaisoku::TestMap.new(configuration: Kaisoku::Configuration.new(project_root: @root, map_path: imported_path))
    imported.import_json(original.export_json)

    expect(imported.entities_for_changed_files(["lib/user.rb"]).map(&:id)).to eq([entity.id])
  end

  it "tracks environment changes as meta dependencies" do
    tracker = Kaisoku::EnvironmentTracker.new(env: { "A" => "1" })

    expect(tracker.dependency.first).to eq("__ENV__")
  end

  it "serves daemon requests over MessagePack RPC" do
    cli = Class.new do
      def initialize(argv)
        @argv = argv
      end

      def call
        @argv == ["eval"] ? 0 : 1
      end
    end
    socket = FakeSocket.new(MessagePack.pack("argv" => ["eval"]))
    server = Kaisoku::Daemon::Server.new(socket_path: "/tmp/unused", cli_factory: ->(argv) { cli.new(argv) })

    server.send(:handle, socket)

    expect(MessagePack.unpack(socket.output)["status"]).to eq(0)
  end

  it "handles preload daemon protocol requests" do
    server = Kaisoku::Preload::Server.new(configuration: tmp_config(@root))
    daemon = Kaisoku::Preload::Daemon.new(socket_path: "/tmp/unused", server: server)
    socket = FakeSocket.new(MessagePack.pack("command" => "refresh", "changed_paths" => ["config/routes.rb"]))

    daemon.send(:handle, socket)
    response = MessagePack.unpack(socket.output)

    expect(response["ok"]).to be(true)
    expect(response["refreshed"]).to be(true)
  end

  it "responds to LSP initialize and save diagnostics" do
    input = lsp_input(
      { jsonrpc: "2.0", id: 1, method: "initialize", params: {} },
      {
        jsonrpc: "2.0",
        method: "textDocument/didSave",
        params: { textDocument: { uri: "file://#{File.join(@root, "lib/user.rb")}" } }
      }
    )
    output = StringIO.new
    config = tmp_config(@root)

    Kaisoku::LSP::Server.new(configuration: config, io: Kaisoku::LSP::MessageIO.new(input: input, output: output)).start

    expect(output.string).to include("textDocumentSync")
    expect(output.string).to include("publishDiagnostics")
  end

  def lsp_input(*messages)
    StringIO.new(messages.map do |message|
      json = JSON.generate(message)
      "Content-Length: #{json.bytesize}\r\n\r\n#{json}"
    end.join)
  end

  class FakeSocket
    attr_reader :output

    def initialize(input)
      @input = input
      @output = +""
    end

    def read = @input

    def write(payload)
      @output << payload
    end

    def close; end
  end
end
