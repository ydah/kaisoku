# frozen_string_literal: true

require "fileutils"
require "kaisoku"
require "tmpdir"

Dir[File.join(__dir__, "support", "**", "*.rb")].sort.each { |file| require file }

module KaisokuSpecHelpers
  def write_file(root, path, content)
    absolute = File.join(root, path)
    FileUtils.mkdir_p(File.dirname(absolute))
    File.write(absolute, content)
    absolute
  end

  def tmp_config(root, adapter: "rspec", method_level_threshold: 20)
    Kaisoku::Configuration.new(
      project_root: root,
      map_path: File.join(root, ".kaisoku", "map.db"),
      adapter: adapter,
      method_level_threshold: method_level_threshold
    )
  end
end

RSpec.configure do |config|
  config.include KaisokuSpecHelpers

  config.around do |example|
    Dir.mktmpdir("kaisoku-spec") do |root|
      @root = root
      example.run
    end
  end

  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = ".rspec_status"

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end
