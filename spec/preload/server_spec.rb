# frozen_string_literal: true

RSpec.describe Kaisoku::Preload::Server do
  it 'tracks preload server generations' do
    server = described_class.new(configuration: tmp_config(@root))
    generation = server.generation

    expect(server.refresh_if_needed(['config/routes.rb'])).to be(true)
    expect(server.generation).to be > generation
    expect(server.status[:last_restart_reason]).to include('config/routes.rb')
  end

  it 'includes heartbeat and worker health in status' do
    server = described_class.new(configuration: tmp_config(@root))

    expect(server.status[:last_heartbeat_at]).to be_a(Integer)
    expect(server.status[:worker_failures]).to eq(0)
    expect(server.status[:healthy]).to be(true)
  end

  it 'marks disabled servers unhealthy' do
    server = described_class.new(configuration: tmp_config(@root))
    server.disable!('manual')

    expect(server).to be_disabled
    expect(server.status[:healthy]).to be(false)
    expect(server.status[:disabled_reason]).to eq('manual')
  end

  it 'refuses to run when disabled' do
    server = described_class.new(configuration: tmp_config(@root))
    server.disable!('manual')

    expect { server.run { :ok } }.to raise_error(Kaisoku::Error, /preload disabled/)
  end
end
