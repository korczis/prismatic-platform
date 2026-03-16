# Development Module

## Elixir/OTP Standards
- All public functions: @moduledoc + @doc + @spec mandatory
- Pattern matching preferred over conditional logic
- GenServer for stateful processes, Task for async work
- Supervision trees for fault tolerance
- ETS for high-performance read-heavy caches

## Quick Setup
```bash
just setup     # Complete environment setup
just serve     # Dev server (port 4000)
just quality   # Quality gates (MANDATORY before commit)
just test      # Full test suite + coverage
```

## Code Quality Gates
- Zero compilation warnings
- Credo strict compliance
- Dialyzer type checking
- 100% test coverage for new/changed code
- Pre-commit hooks enforce all doctrine pillars

## Testing Requirements (TACH Doctrine)
- **Unit Tests**: Every lib/*.ex module must have corresponding _test.exs
- **Property Tests**: Pure modules (validators, parsers) must use ExUnitProperties
- **Integration Tests**: Cross-app modules need @tag :integration tests
- **E2E Tests**: LiveView/Controller changes need Wallaby @tag :e2e tests
- **Benchmarks**: Performance-critical code needs Benchee benchmarks

## Architecture Patterns
- Umbrella app structure: 140 apps in apps/
- Feature-grouped organization (not file-type grouped)
- Composition over inheritance
- Behaviour-based abstractions for pluggable backends

## Best Practices Guide
See [Ultimate Best Practices Guide](../../../docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md)
