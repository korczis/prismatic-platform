# CLAUDE.md - PrismaticReleaseManagement

## Overview

Comprehensive release management infrastructure for the Prismatic Platform. Provides end-to-end release orchestration including version management, quality gate enforcement, changelog generation, Git operations, and metrics collection. Implements the NO MERCY, NO DOUBTS doctrine for bulletproof releases.

**Status**: Active Development
**Architecture**: Elixir/OTP (GenServer + Supervision Tree)
**Integration**: Core platform component with LiveView web interface

## Key Features

* **Version Management** - Semantic versioning with automatic bumping and validation
* **Quality Gates** - Comprehensive quality enforcement across 9 domains
* **Changelog Generation** - Automated changelog from Git commits and issues
* **Git Operations** - Safe Git operations with rollback capabilities
* **Release Coordination** - End-to-end release process orchestration
* **Metrics Collection** - Performance insights and trend analysis
* **Web Interface** - LiveView dashboard for release management

## Core Modules

### Release Coordination
- `PrismaticReleaseManagement` - Main facade module
- `ReleaseCoordinator` - Central release orchestration GenServer
- `Supervisor` - Hierarchical supervision tree
- `Telemetry` - Comprehensive metrics and events

### Version Management
- `VersionManager` - Semantic version parsing, bumping, validation
- Supports Git tags, mix.exs, VERSION file sources
- Automatic version detection with priority ordering

### Quality Gates (NO MERCY Mode)
- `QualityGates` - 9-domain quality enforcement
- **Domains**: Compilation, Tests, Static Analysis, Coverage, Documentation, Performance, Security, Consistency
- **Scoring**: Weighted quality scores with thresholds
- **Enforcement**: Critical vs. warning gates with fail-fast options

### Git Operations
- `GitOperations` - Safe Git operations with rollback support
- Operations: status, commit, tag, push, rollback
- Safety features: working tree validation, atomic operations

### Changelog Generation
- `ChangelogGenerator` - Automated changelog from Git history
- **Format**: Keep a Changelog markdown format
- **Categorization**: Conventional commits + keyword detection
- **Integration**: GitHub/GitLab issue linking

### Metrics & Analytics
- `MetricsCollector` - Comprehensive metrics collection and analysis
- **Storage**: ETS tables with disk persistence
- **Categories**: Release, Quality, Performance, Git, Team metrics
- **Insights**: Performance recommendations and trend analysis

## Mix Tasks

### Release Operations

```bash
# Create new release
mix release.create patch                    # Patch release
mix release.create minor --message "..."    # Minor with message
mix release.create major --dry-run          # Test major release
mix release.create patch --force            # Skip quality gates

# Release status
mix release.status                          # Basic status
mix release.status --detailed               # With metrics
mix release.status --format=json            # JSON output
mix release.status --section=quality        # Quality focus
```

### Quality Management

```bash
mix release.quality                         # Run all quality gates
mix release.quality --category=tests        # Run specific category
mix release.quality --strict                # Strict mode
```

### Version Management

```bash
mix release.version                         # Show current version
mix release.version.bump patch              # Bump version only
mix release.version.list                    # List all versions
```

### Changelog Operations

```bash
mix release.changelog                       # Generate for current
mix release.changelog v1.0.0..v1.1.0      # Between versions
mix release.changelog --format=json        # JSON format
```

## Quality Gates

### Domain Configuration

| Domain | Weight | Threshold | Critical | Description |
|--------|--------|-----------|----------|-------------|
| **Compilation** | 20% | 100% | ✅ | Zero compilation warnings/errors |
| **Tests** | 20% | 100% | ✅ | All tests pass, coverage ≥80% |
| **Static Analysis (Credo)** | 8% | 95% | ❌ | Code quality and consistency |
| **Static Analysis (Dialyzer)** | 7% | 100% | ❌ | Type analysis and contracts |
| **Coverage** | 15% | 80% | ❌ | Code coverage via ExCoveralls |
| **Documentation** | 10% | 85% | ❌ | @spec coverage and docs |
| **Performance** | 10% | 90% | ❌ | Page loads <250ms |
| **Security** | 5% | 95% | ❌ | Dependency audit |
| **Consistency** | 5% | 100% | ❌ | Formatting and style |

### Enforcement Levels

- **CRITICAL** gates must pass (compilation, tests)
- **NON-CRITICAL** gates contribute to overall score
- **NO MERCY** mode requires ≥90% overall score
- **FORCE** mode bypasses all gates (emergency only)

## API Usage

### Basic Release Creation

```elixir
# Create patch release
{:ok, release} = PrismaticReleaseManagement.create_release(:patch)

# Create minor release with options
{:ok, release} = PrismaticReleaseManagement.create_release(:minor, %{
  message: "New features and improvements",
  changelog_sections: [:added, :fixed],
  dry_run: false
})
```

### Version Management

```elixir
# Get current version
{:ok, version} = PrismaticReleaseManagement.current_version()

# Generate changelog
{:ok, changelog} = PrismaticReleaseManagement.generate_changelog("v1.0.0", "HEAD")
```

### Quality Gates

```elixir
# Run all quality gates
{:ok, results} = PrismaticReleaseManagement.run_quality_gates()

# Run specific categories
{:ok, results} = PrismaticReleaseManagement.run_quality_gates(%{
  categories: [:compilation, :tests, :static_analysis]
})
```

### System Status

```elixir
# Get system health
{:ok, status} = PrismaticReleaseManagement.system_status()

# Get release metrics
{:ok, metrics} = PrismaticReleaseManagement.release_metrics(:month)
```

## Configuration

### Application Configuration

```elixir
config :prismatic_release_management,
  # Quality gates
  quality_gates: [
    strict_mode: true,
    required_coverage: 80.0,
    max_warnings: 0
  ],

  # Git operations
  git_operations: [
    require_clean_working_tree: true,
    push_after_tag: true,
    sign_tags: false
  ],

  # Changelog
  changelog: [
    format: :markdown,
    include_authors: true,
    include_links: true
  ],

  # Versioning
  versioning: [
    scheme: :semantic,
    prefix: "v"
  ]
```

### Environment Variables

```bash
export GITHUB_TOKEN="ghp_..."           # GitHub API access
export GITLAB_TOKEN="glpat-..."         # GitLab API access
export RELEASE_ENVIRONMENT="production" # Release environment
```

## Web Interface

Access the release management dashboard at `/releases` when integrated with PrismaticWeb.

### Routes

- `/releases` - Release dashboard and overview
- `/releases/create` - Interactive release creation
- `/releases/:id` - Release details and history
- `/releases/metrics` - Metrics and analytics dashboard
- `/releases/quality` - Quality gate monitoring

### Features

- **Real-time Status** - Live release progress tracking
- **Interactive Creation** - Step-by-step release wizard
- **Metrics Dashboard** - Visual analytics and trends
- **Quality Monitoring** - Quality gate results and history
- **Git Integration** - Repository status and operations

## Testing

```bash
# Run all tests
mix test --app prismatic_release_management

# Run with coverage
mix test --cover --app prismatic_release_management

# Property-based testing
mix test --only property --app prismatic_release_management
```

### Test Categories

- `test/unit/` - Unit tests for individual modules
- `test/integration/` - Integration tests for workflows
- `test/property/` - Property-based testing with StreamData

## Development Workflow

### Adding New Quality Gates

1. Define gate in `@quality_gates` list
2. Implement check function in `QualityGates` module
3. Add tests for the new gate
4. Update documentation

### Extending Version Management

1. Add new version source in `VersionManager`
2. Update detection priority order
3. Implement parsing and validation
4. Add comprehensive tests

### Custom Release Workflows

1. Extend `ReleaseCoordinator` with new operations
2. Add corresponding Mix tasks
3. Update web interface if needed
4. Document new workflows

## Monitoring & Observability

### Telemetry Events

The system emits comprehensive telemetry events:

```elixir
# Release coordination
[:release, :coordination, :start]
[:release, :coordination, :success]
[:release, :coordination, :exception]

# Version management
[:release, :version, :bump, :success]
[:release, :version, :current]

# Quality gates
[:release, :quality, :check, :success]
[:release, :quality, :gate, :passed]
[:release, :quality, :gate, :failed]

# Git operations
[:release, :git, :commit, :success]
[:release, :git, :tag, :success]
[:release, :git, :push, :success]

# Metrics
[:release, :count]
[:release, :duration]
[:release, :quality_score]
```

### Health Monitoring

```elixir
# Application health check
{:ok, health} = PrismaticReleaseManagement.Application.health_check()

# Supervisor status
{:ok, children} = PrismaticReleaseManagement.Supervisor.children_status()
```

## Integration

### PrismaticWeb Integration

The release management system integrates seamlessly with PrismaticWeb:

```elixir
# Add to router.ex
scope "/releases", PrismaticReleaseWeb do
  live "/", ReleaseLive.Index, :index
  live "/create", ReleaseLive.Create, :create
  live "/:id", ReleaseLive.Show, :show
end
```

### External Tools

- **GitHub Actions** - CI/CD pipeline integration
- **GitLab CI** - Alternative CI/CD support
- **Slack/Discord** - Release notifications
- **PagerDuty** - Alert integration for failures

## Performance

### Benchmarks

- **Quality Gates**: ~45-120s (parallel execution)
- **Version Bump**: <1s (in-memory operations)
- **Changelog Generation**: ~2-15s (depends on commit history)
- **Git Operations**: ~1-5s (network dependent)
- **Overall Release**: ~60-180s (quality gate dependent)

### Optimization

- **Parallel Quality Gates** - Non-critical gates run in parallel
- **Caching** - Version and metrics caching with ETS
- **Incremental Changelog** - Smart changelog generation
- **Connection Pooling** - HTTP client optimization

## Security

### Access Control

- **API Authentication** - Token-based API access
- **Web Authentication** - Integration with PrismaticWeb auth
- **Git Credentials** - Secure credential management
- **Audit Trail** - Complete operation logging

### Safe Operations

- **Rollback Support** - All Git operations support rollback
- **Dry Run Mode** - Test operations without side effects
- **Working Tree Validation** - Prevent operations on dirty trees
- **Force Mode Warnings** - Clear warnings for bypass operations

## Troubleshooting

### Common Issues

1. **Quality Gates Failing** - Check specific gate output with `mix release.status --section=quality`
2. **Git Operations Failing** - Verify working tree is clean and credentials are configured
3. **Version Detection Issues** - Check Git tags, mix.exs, and VERSION file consistency
4. **Performance Issues** - Use `--parallel` flag for quality gates

### Debug Mode

```elixir
# Enable debug logging
config :logger, level: :debug

# Trace specific operations
{:ok, _} = :dbg.tracer()
:dbg.p(all, c)
:dbg.tpl(PrismaticReleaseManagement.ReleaseCoordinator, cx)
```

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [PrismaticCore](../prismatic_core/CLAUDE.md)
- [Release Web Interface](../prismatic_release_web/CLAUDE.md)
- [Quality Standards](.aiad/policies/no-mercy-no-doubts-enforcement.policy.md)

---

**Built for bulletproof releases. Ready for production.**

*Release Management Infrastructure v1.0*
*Last Updated: 2024-02-22*
*NO MERCY, NO DOUBTS Compliant*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)