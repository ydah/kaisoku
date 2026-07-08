# frozen_string_literal: true

RSpec.describe "runner and worker execution boundaries" do
  it "wraps worker execution in the Rails reloader boundary" do
    config = tmp_config(@root)
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[User]", file: "spec/user_spec.rb")
    wrapper = KaisokuSpecHelpers::RecordingReloader.new
    result = Kaisoku::Worker.new(
      adapter: KaisokuSpecHelpers::FakeAdapter.new(config),
      collector: KaisokuSpecHelpers::FakeCollector.new,
      rails_integration: wrapper
    ).run(entity)

    expect(wrapper.called).to be(true)
    expect(result.status).to eq("passed")
  end

  it "wraps runner execution in the Rails reloader boundary" do
    config = tmp_config(@root)
    map = Kaisoku::TestMap.new(configuration: config)
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[User]", file: "spec/user_spec.rb")
    wrapper = KaisokuSpecHelpers::RecordingReloader.new

    Kaisoku::Runner.new(
      adapter: KaisokuSpecHelpers::FakeAdapter.new(config),
      test_map: map,
      collector: KaisokuSpecHelpers::FakeCollector.new,
      rails_integration: wrapper
    ).run([entity])

    expect(wrapper.called).to be(true)
  end

  it "turns worker exceptions into failed entity results" do
    adapter = Class.new(KaisokuSpecHelpers::FakeAdapter) do
      def run(_entities, reporter:)
        raise "boom"
      end
    end.new(tmp_config(@root))
    entity = Kaisoku::Entity.new(adapter: "rspec", identifier: "spec/user_spec.rb[User]", file: "spec/user_spec.rb")

    result = Kaisoku::Worker.new(adapter: adapter, collector: KaisokuSpecHelpers::FakeCollector.new).run(entity)

    expect(result).to be_failed
    expect(result.error).to include("boom")
  end
end
