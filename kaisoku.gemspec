# frozen_string_literal: true

require_relative 'lib/kaisoku/version'

Gem::Specification.new do |spec|
  spec.name = 'kaisoku'
  spec.version = Kaisoku::VERSION
  spec.authors = ['Yudai Takada']
  spec.email = ['t.yudai92@gmail.com']

  spec.summary = 'Research-backed regression test selection for Ruby.'
  spec.description = 'Kaisoku selects impacted Ruby tests with safe fallbacks, dependency maps, parallel execution, and evaluation tooling.'
  spec.homepage = 'https://github.com/ydah/kaisoku'
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.2.0'
  spec.metadata['allowed_push_host'] = 'https://rubygems.org'
  spec.metadata['homepage_uri'] = spec.homepage
  spec.metadata['source_code_uri'] = spec.homepage
  spec.metadata['rubygems_mfa_required'] = 'true'

  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ Gemfile .gitignore .rspec spec/ .github/])
    end
  end
  spec.bindir = 'exe'
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ['lib']

  spec.add_dependency 'listen', '>= 3.0'
  spec.add_dependency 'minitest', '>= 5.0'
  spec.add_dependency 'msgpack', '>= 1.8'
  spec.add_dependency 'prism', '>= 1.0'
  spec.add_dependency 'sqlite3', '>= 1.7'
end
