# frozen_string_literal: true

RSpec.describe Kaisoku::MethodMap do
  it "calculates method and top-level checksums" do
    write_file(@root, "lib/user.rb", "class User\n  def name\n    'Ada'\n  end\nend\n")
    checksums = described_class.new(configuration: tmp_config(@root)).checksums("lib/user.rb")

    expect(checksums.keys).to include("lib/user.rb#name", "lib/user.rb#__toplevel__")
  end

  it "maps touched lines to method dependency keys" do
    write_file(@root, "lib/user.rb", "class User\n  def name\n    'Ada'\n  end\nend\n")
    keys = described_class.new(configuration: tmp_config(@root)).keys_for_lines("lib/user.rb", [2])

    expect(keys).to eq(["lib/user.rb#name"])
  end

  it "returns top-level key for top-level touched lines" do
    write_file(@root, "lib/user.rb", "VALUE = 1\nclass User\nend\n")
    keys = described_class.new(configuration: tmp_config(@root)).keys_for_lines("lib/user.rb", [1])

    expect(keys).to eq(["lib/user.rb#__toplevel__"])
  end

  it "ignores non-Ruby files" do
    write_file(@root, "README.md", "# User\n")

    expect(described_class.new(configuration: tmp_config(@root)).checksums("README.md")).to eq({})
  end
end
