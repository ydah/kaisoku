<div align="center">

# Kaisoku

<p align="center">
  <a href="https://rubygems.org/gems/kaisoku"><img src="https://img.shields.io/gem/v/kaisoku?style=flat-square&amp;label=gem&amp;color=319e8c&amp;logo=rubygems&amp;logoColor=white" alt="RubyGems version"></a>
  <a href="https://rubygems.org/gems/kaisoku"><img src="https://img.shields.io/gem/dt/kaisoku?style=flat-square&amp;label=downloads&amp;color=4d69af" alt="Total RubyGems downloads"></a>
  <a href="kaisoku.gemspec"><img src="https://img.shields.io/badge/Ruby-3.2%2B-cc342d?style=flat-square&amp;logo=ruby&amp;logoColor=white" alt="Ruby &gt;= 3.2.0"></a>
  <a href="https://github.com/ydah/kaisoku/actions/workflows/main.yml"><img src="https://img.shields.io/github/actions/workflow/status/ydah/kaisoku/main.yml?style=flat-square&amp;branch=main&amp;label=CI" alt="CI status"></a>
  <a href="LICENSE.txt"><img src="https://img.shields.io/badge/license-MIT-356aa0?style=flat-square" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://github.com/ydah/kaisoku/actions/workflows/codeql.yml"><img src="https://img.shields.io/github/actions/workflow/status/ydah/kaisoku/codeql.yml?style=flat-square&amp;branch=main&amp;label=CodeQL" alt="CodeQL status"></a>
  <a href="https://github.com/ydah/kaisoku/actions/workflows/zizmor.yml"><img src="https://img.shields.io/github/actions/workflow/status/ydah/kaisoku/zizmor.yml?style=flat-square&amp;branch=main&amp;label=zizmor" alt="zizmor status"></a>
  <a href="https://github.com/ydah/kaisoku/issues"><img src="https://img.shields.io/github/issues/ydah/kaisoku?style=flat-square&amp;label=issues" alt="Open issues"></a>
</p>

<p align="center">
  <a href="#installation">Installation</a> · <a href="#usage">Usage</a> · <a href="#features">Features</a> · <a href="#development">Development</a> · <a href="#contributing">Contributing</a>
</p>

</div>

Kaisoku is a research-backed Ruby test feedback engine for safe regression test
selection. It records dynamic dependencies per test entity, selects the tests
affected by a change, and falls back to a full run when it cannot preserve
safety.

## Installation

Install the gem and add it to your application's Gemfile by executing:

```bash
bundle add kaisoku
```

If bundler is not being used to manage dependencies, install the gem by
executing:

```bash
gem install kaisoku
```

## Usage

Build the initial dependency map:

```bash
kaisoku map build
```

Run tests affected by changed files:

```bash
kaisoku run app/models/user.rb
```

Run all tests or previous failures:

```bash
kaisoku run --all
kaisoku run --failed
```

Start watch mode:

```bash
kaisoku watch app lib spec
```

Inspect map health and preload state:

```bash
kaisoku doctor --preload
```

Export and import dependency maps for CI or cache reuse:

```bash
kaisoku map export > .kaisoku/map.json
kaisoku map import .kaisoku/map.json
```

Evaluate selection quality:

```bash
kaisoku eval --total 100 --selected 12 --ci
kaisoku eval --commits 20 --json-report .kaisoku/eval-report.json
```

Unsafe predictive mode is explicit:

```bash
kaisoku run --predictive
```

## Supported Frameworks

- RSpec
- minitest
- test-unit
- Cucumber

Select an adapter with `--adapter`:

```bash
kaisoku run lib/user.rb --adapter minitest
```

## Features

- Dynamic file-level dependency maps stored in SQLite
- Smart Ruby checksums that ignore comments while preserving semantic magic comments
- Safe fallback rules for unknown files, boot-impact files, Ruby/Gemfile changes, and stale maps
- Fork-based parallel scheduling and failure-first prioritization
- Watch mode, daemon RPC, console/TUI/JSON/JUnit reporters, and map export/import
- Hot-file diagnostics and method-level HyRTS policy
- Evaluation commands for selection metrics, JSON reports, CI history, commit replay, and mutation seeding
- Preload integrity tracking, Rails-specific hooks, and inline snapshot matcher support

## Development

After checking out the repo, run:

```bash
bundle install
```

Run the test suite:

```bash
bundle exec rake
```

Run the executable from the checkout:

```bash
bundle exec ruby -Ilib exe/kaisoku --help
```

Build the gem locally:

```bash
gem build kaisoku.gemspec
```

## Contributing

Bug reports and pull requests are welcome on GitHub at
https://github.com/ydah/kaisoku.

## License

The gem is available as open source under the terms of the MIT License.
