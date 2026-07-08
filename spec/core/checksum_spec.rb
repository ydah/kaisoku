# frozen_string_literal: true

RSpec.describe Kaisoku::Checksum do
  it "ignores Ruby comments when calculating smart checksums" do
    path = write_file(@root, "lib/user.rb", "# first comment\nclass User\nend\n")
    first = described_class.new.digest(path)

    write_file(@root, "lib/user.rb", "# different comment\nclass User\nend\n")

    expect(described_class.new.digest(path)).to eq(first)
  end

  it "keeps magic comments in Ruby smart checksums" do
    path = write_file(@root, "lib/user.rb", "# frozen_string_literal: true\nclass User\nend\n")
    first = described_class.new.digest(path)

    write_file(@root, "lib/user.rb", "# frozen_string_literal: false\nclass User\nend\n")

    expect(described_class.new.digest(path)).not_to eq(first)
  end

  it "hashes non-Ruby files by raw bytes" do
    path = write_file(@root, "config/settings.yml", "name: ada\n")
    first = described_class.new.digest(path)

    write_file(@root, "config/settings.yml", "name: grace\n")

    expect(described_class.new.digest(path)).not_to eq(first)
  end

  it "returns nil for missing files" do
    expect(described_class.new.digest(File.join(@root, "missing.rb"))).to be_nil
  end
end
