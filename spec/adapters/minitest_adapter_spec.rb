# frozen_string_literal: true

RSpec.describe Kaisoku::Adapters::MinitestAdapter do
  it "discovers minitest classes" do
    write_file(@root, "test/user_test.rb", "class UserTest < Minitest::Test\nend\n")

    entity = described_class.new(configuration: tmp_config(@root, adapter: "minitest")).discover.first

    expect(entity.identifier).to eq("test/user_test.rb[UserTest]")
  end

  it "falls back to file entity when no class is present" do
    write_file(@root, "test/user_test.rb", "puts 'test'\n")

    entity = described_class.new(configuration: tmp_config(@root, adapter: "minitest")).discover.first

    expect(entity.identifier).to eq("test/user_test.rb[file]")
  end

  it "runs minitest entities in process" do
    write_file(@root, "test/user_test.rb", <<~RUBY)
      require "minitest"

      class UserTest < Minitest::Test
        def test_truth
          assert true
        end
      end
    RUBY
    adapter = described_class.new(configuration: tmp_config(@root, adapter: "minitest"))
    events = []

    adapter.run([adapter.discover.first], reporter: nil) { |event, _entity, payload| events << [event, payload] }

    expect(events.last.last[:status]).to eq("passed")
  end
end
