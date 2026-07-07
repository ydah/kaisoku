# Kaisoku

Kaisoku is a Ruby test feedback engine built around safe regression test selection.
It records dynamic file dependencies per test entity, selects affected tests for a
change, and falls back to all tests when it cannot preserve safety.

## Features

- Dynamic file-level dependency maps stored in SQLite
- Smart Ruby checksums that ignore comments but keep semantic magic comments
- Safe fallback rules for unknown files, boot-impact files, Ruby/Gemfile changes, and stale maps
- RSpec, minitest, test-unit, and Cucumber adapter boundaries
- Fork-based parallel scheduling and failure-first prioritization
- Watch mode, daemon RPC, console/TUI/JSON/JUnit reporters, and map export/import
- Hot-file diagnostics for HyRTS tuning and method-level fallback safety checks
- Evaluation commands for selection metrics, JSON reports, CI history, commit replay, and simple mutation seeding
- Preload integrity tracking, Rails-specific hooks, and inline snapshot matcher support

## Usage

```bash
exe/kaisoku map build
exe/kaisoku map hot --threshold 20
exe/kaisoku run app/models/user.rb
exe/kaisoku run --all --workers 4 --method-threshold 20
exe/kaisoku watch app lib spec
exe/kaisoku doctor --preload
exe/kaisoku eval --total 100 --selected 12 --ci
exe/kaisoku eval --commits 20 --json-report .kaisoku/eval-report.json
```

Unsafe predictive mode is explicit:

```bash
exe/kaisoku run --predictive
```

## Development

Run the test suite:

```bash
rspec
```

## License

MIT
