# CLAUDE.md - Prismatic Plugin Kit

## Overview

`prismatic_plugin_kit` is a comprehensive framework for third-party plugin development in the Prismatic Platform ecosystem. It provides standardized behaviors, configuration management, testing infrastructure, and development tooling to enable rapid, reliable plugin development.

**Status**: Complete Framework - Production Ready
**Created**: 2025-02-21 (Plugin Kit Mission)
**LOC**: ~4,500 lines (behaviors, infrastructure, generators, tests)

## Purpose

This application provides:

- **Standardized Behaviors** - Type-safe plugin interfaces with comprehensive contracts
- **Plugin Lifecycle Management** - Registration, initialization, execution, health monitoring
- **Configuration Validation** - Schema-based config validation with defaults and constraints
- **Rate Limiting** - Per-plugin token bucket rate limiting with automatic refill
- **Development Tooling** - Plugin generators, contract testing, scaffolding tools
- **Production Infrastructure** - Health monitoring, telemetry, error handling

## Architecture

### Key Components

#### 1. Behavior System

**`PrismaticPluginKit.Behaviours.Plugin`** (Base behavior - 180+ lines)
- Core plugin lifecycle interface
- Defines `plugin_info/0`, `init/1`, `execute/3`, `health_check/1`, `terminate/2`
- Plugin metadata and configuration schema
- Standardized error handling patterns

**`PrismaticPluginKit.Behaviours.Source`** (Source plugins - 300+ lines)
- Extends base plugin behavior for data source plugins
- Defines `search/3`, `get_details/3`, `rate_limit_info/1`
- Standardized search result format
- Rate limiting integration
- Example: API integrations, database connectors, web scrapers

**Additional Behaviors** (Planned/Extensible):
- `PrismaticPluginKit.Behaviours.Validation` - Data validation plugins
- `PrismaticPluginKit.Behaviours.Analysis` - Data analysis plugins
- `PrismaticPluginKit.Behaviours.Export` - Data export plugins

#### 2. Core Infrastructure

**`PrismaticPluginKit.Infrastructure.PluginManager`** (Plugin orchestration - 350+ lines)
- Plugin registration and lifecycle management
- Configuration validation and state management
- Plugin execution with timeout protection
- Health monitoring and failure detection
- ETS-based plugin registry with atomic operations
- Telemetry events for monitoring

**`PrismaticPluginKit.Infrastructure.ConfigValidator`** (Configuration validation - 250+ lines)
- Schema-based configuration validation
- Type coercion and constraint checking
- Detailed error messages with field-level validation
- Support for required fields, defaults, min/max, regex, enums
- Extensible validation framework

**`PrismaticPluginKit.Infrastructure.RateLimiter`** (Rate limiting - 280+ lines)
- Per-plugin token bucket rate limiting
- ETS-based high-performance token storage
- Automatic background token refill (GenServer)
- Configurable limits per plugin type
- Graceful degradation (returns `:rate_limited` instead of crashing)
- Wait-for-rate-limit with timeout support

#### 3. Schema Definitions

**`PrismaticPluginKit.Schemas.PluginResult`** (Standardized results - 200+ lines)
- Unified result format for all plugin operations
- Action, data, metadata, timestamp, plugin info
- Validation helpers and JSON serialization
- Helper functions for metadata management
- Result counting and formatting utilities

#### 4. Development Tooling

**`Mix.Tasks.Prismatic.Gen.Plugin`** (Plugin generator - 150+ lines)
- Command-line plugin scaffolding tool
- Support for all plugin types (source, validation, analysis, export)
- Configurable templates with author, license, module naming
- Generates plugin module, tests, and usage examples
- Intelligent module naming and file path generation

**`PrismaticPluginKit.Generator.PluginTemplate`** (Code generation - 400+ lines)
- Type-specific plugin templates with complete implementations
- Generates working plugin code with documentation
- Includes configuration schema examples
- Creates comprehensive test suites
- Produces runnable usage examples

**`PrismaticPluginKit.Generator.ModuleNaming`** (Naming utilities - 150+ lines)
- Consistent naming conventions across plugin types
- Module name to file path conversion
- Plugin name to identifier mapping
- Validation of naming formats

#### 5. Testing Framework

**`PrismaticPluginKit.ContractTest`** (Automated testing - 400+ lines)
- Comprehensive contract testing framework
- Automatic behavior compliance validation
- Type-specific test generation for each plugin type
- Property-based testing for edge cases
- Concurrent execution testing
- Configuration validation testing

## Implementation Status (Complete)

### Delivered Components
- ✅ Complete behavior system with base Plugin + Source behaviors
- ✅ Full infrastructure stack (PluginManager, ConfigValidator, RateLimiter)
- ✅ Schema definitions with validation and serialization
- ✅ Plugin generator with type-specific templates
- ✅ Contract testing framework with automated test generation
- ✅ Comprehensive documentation and examples
- ✅ Production-ready error handling and monitoring
- ✅ Integration with PrismaticOsintCore for OSINT plugin extraction

### Framework Features
- **Type Safety**: All behaviors use comprehensive @spec definitions
- **Error Handling**: Consistent error patterns with structured reasons
- **Performance**: ETS-based registries, optimized for high-throughput
- **Monitoring**: Built-in telemetry events and health checking
- **Testing**: Automated contract testing with property-based validation
- **Documentation**: Generated docs, examples, and comprehensive guides

## Dependencies

- **Elixir**: 1.19+
- **Phoenix**: 1.7+ (for telemetry and utilities)
- **Jason**: 1.4+ (JSON encoding/decoding)
- **Telemetry**: 1.3+ (metrics and monitoring)
- **Internal Dependencies**:
  - `{:prismatic_osint_core, in_umbrella: true}` - For OSINT behavior extraction
  - `{:prismatic_storage_core, in_umbrella: true}` - For storage abstractions

## Usage Examples

### Creating a Plugin

```bash
# Generate new source plugin
mix prismatic.gen.plugin MyAPISource --type source --author "Developer Name"
```

This generates:
- `lib/my_app/plugins/my_api_source.ex` - Main plugin module
- `test/my_app/plugins/my_api_source_test.exs` - Contract tests
- `examples/my_api_source_example.exs` - Usage example

### Plugin Implementation

```elixir
defmodule MyApp.Plugins.MyAPISource do
  @behaviour PrismaticPluginKit.Behaviours.Source

  def plugin_info do
    %{
      name: :my_api_source,
      version: "1.0.0",
      type: :source,
      description: "Custom API data source",
      author: "Developer Name",
      license: "MIT",
      capabilities: [:search, :details],
      config_schema: %{
        api_key: {:string, required: true},
        base_url: {:string, default: "https://api.example.com"},
        timeout: {:integer, default: 30_000, min: 1000, max: 60_000}
      }
    }
  end

  def init(config) do
    # Validate and initialize plugin state
    {:ok, config}
  end

  def search(query, options, state) do
    # Implement search logic
    results = perform_api_search(query, options, state)

    {:ok, PluginResult.new(
      action: :search,
      data: format_results(results),
      metadata: %{query: query, count: length(results)}
    )}
  end

  # ... other callbacks
end
```

### Plugin Registration and Usage

```elixir
# Register plugin
config = %{api_key: "***REMOVED***", timeout: 5000}
{:ok, :my_api_source} = PrismaticPluginKit.register_plugin(MyAPISource, config)

# Execute plugin action
{:ok, result} = PrismaticPluginKit.execute_plugin(:my_api_source, :search, %{
  query: "search term",
  options: %{limit: 10}
})

# Check results
IO.puts("Found #{PluginResult.count(result)} results")
Enum.each(result.data, fn item ->
  IO.puts("- #{item.title}")
end)
```

### Contract Testing

```elixir
defmodule MyAPISourceTest do
  use ExUnit.Case
  use PrismaticPluginKit.ContractTest,
    behaviour: PrismaticPluginKit.Behaviours.Source,
    module: MyApp.Plugins.MyAPISource

  # Contract tests automatically generated:
  # - plugin_info/0 validation
  # - init/1 with valid/invalid configs
  # - execute/3 for all capabilities
  # - health_check/1 validation
  # - concurrent execution safety
  # - result format compliance
  # - error handling consistency
end
```

## Configuration Examples

### Plugin Manager Configuration

```elixir
config :prismatic_plugin_kit, PrismaticPluginKit.Infrastructure.PluginManager,
  health_check_interval: 30_000,  # Health check every 30 seconds
  startup_timeout: 10_000,        # Plugin init timeout
  execution_timeout: 30_000,      # Plugin execution timeout
  max_retries: 3                  # Max health check failures before unhealthy

config :prismatic_plugin_kit, PrismaticPluginKit.Infrastructure.RateLimiter,
  default_limits: %{
    max_tokens: 100,        # Burst capacity
    refill_rate: 10,       # Tokens per second
    refill_interval: 1000  # Refill every 1 second
  },
  plugin_limits: %{
    # Plugin-specific limits
    my_api_source: %{max_tokens: 50, refill_rate: 5, refill_interval: 1000}
  }
```

### Plugin Configuration Schema

```elixir
config_schema: %{
  # Required string
  api_key: {:string, required: true},

  # Optional with default
  base_url: {:string, default: "https://api.example.com"},

  # Integer with constraints
  timeout: {:integer, default: 30_000, min: 1000, max: 60_000},

  # Boolean with default
  enabled: {:boolean, default: true},

  # Enumerated values
  format: {:atom, default: :json, in: [:json, :xml, :csv]},

  # String with regex validation
  email: {:string, regex: ~r/^[^@]+@[^@]+\.[^@]+$/}
}
```

## Testing

### Running Tests

```bash
# Run all plugin kit tests
cd apps/prismatic_plugin_kit
mix test

# Run with coverage
mix test --cover

# Run specific behavior tests
mix test test/prismatic_plugin_kit/behaviours/

# Run infrastructure tests
mix test test/prismatic_plugin_kit/infrastructure/

# Run generated plugin example
mix run examples/my_plugin_example.exs
```

### Generated Plugin Testing

```bash
# After generating a plugin
mix prismatic.gen.plugin TestSource --type source

# Test the generated plugin
mix test test/my_app/plugins/test_source_test.exs

# Run the generated example
mix run examples/test_source_example.exs
```

## Performance Characteristics

- **Plugin Registration**: O(1) with ETS atomic operations
- **Plugin Execution**: Minimal overhead with direct behavior dispatch
- **Rate Limiting**: O(1) token bucket operations with atomic ETS updates
- **Health Monitoring**: Parallel health checks with timeout protection
- **Memory Usage**: Minimal overhead, plugins manage their own state
- **Concurrency**: Full concurrent execution support with isolation

## Development Guidelines

### Creating New Plugin Types

1. Define behavior in `lib/prismatic_plugin_kit/behaviours/`
2. Add type-specific template in `PrismaticPluginKit.Generator.PluginTemplate`
3. Update contract tests in `PrismaticPluginKit.ContractTest`
4. Add plugin generator support in `Mix.Tasks.Prismatic.Gen.Plugin`
5. Create comprehensive documentation and examples

### Configuration Schema Best Practices

- Use descriptive field names with clear validation constraints
- Provide sensible defaults for optional fields
- Add regex validation for format-sensitive fields (emails, URLs)
- Use enums for limited option sets
- Include min/max constraints for numeric values

### Testing Guidelines

- Always use contract testing framework for plugin compliance
- Add plugin-specific tests for custom functionality
- Test error conditions and edge cases
- Verify resource cleanup in terminate/2
- Test concurrent execution scenarios

## Integration Points

### With PrismaticOsintCore

The Plugin Kit extracts and generalizes patterns from `PrismaticOsintCore`:
- Source behavior extracted from OSINT provider patterns
- Rate limiting infrastructure generalized from OSINT rate limiter
- Configuration validation patterns standardized
- Health monitoring abstracted from OSINT health checks

### With Prismatic Platform

Plugin Kit integrates with the broader Prismatic Platform:
- Telemetry events follow platform conventions
- Error handling matches platform patterns
- Configuration follows platform standards
- Documentation integrates with platform docs

## Migration Path

For existing OSINT providers wanting to use Plugin Kit:

1. **Generate new plugin**: `mix prismatic.gen.plugin MyProvider --type source`
2. **Migrate implementation**: Copy core logic to generated template
3. **Update configuration**: Convert to Plugin Kit schema format
4. **Add tests**: Use contract testing framework
5. **Validate**: Run comprehensive test suite
6. **Deploy**: Register with plugin manager

## Extension Points

The framework is designed for extensibility:

### Custom Behaviors
- Implement `PrismaticPluginKit.Behaviours.Plugin` as base
- Add type-specific callbacks and constraints
- Create corresponding templates and tests

### Custom Infrastructure
- Extend `PluginManager` with custom registration logic
- Add new validation rules to `ConfigValidator`
- Implement custom rate limiting strategies in `RateLimiter`

### Custom Generators
- Add new plugin type templates
- Extend naming conventions
- Create custom scaffolding tools

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall project architecture
- **[OSINT Core Documentation](../prismatic_osint_core/CLAUDE.md)** - Original OSINT patterns
- **[Storage Core](../prismatic_storage_core/CLAUDE.md)** - Storage abstractions
- **[Examples Repository](https://github.com/prismatic/plugin-examples)** - Plugin examples

## Troubleshooting

### Common Issues

**Plugin Registration Fails**
```elixir
# Error: {:error, {:invalid_config, field}}
# Solution: Check configuration schema and provide required fields
config = %{api_key: "required-key", timeout: 30_000}
```

**Rate Limit Exceeded**
```elixir
# Error: {:error, :rate_limited}
# Solution: Configure appropriate rate limits or implement backoff
RateLimiter.configure(:my_plugin, %{max_tokens: 200, refill_rate: 20})
```

**Plugin Health Check Fails**
```elixir
# Error: {:error, :api_unavailable}
# Solution: Implement robust health check with proper error handling
def health_check(state) do
  case HTTPoison.get("#{state.base_url}/health") do
    {:ok, %{status_code: 200}} -> :ok
    _ -> {:error, :api_unavailable}
  end
end
```

**Contract Tests Failing**
```elixir
# Error: Expected {:ok, PluginResult}, got {:error, reason}
# Solution: Ensure all callbacks return proper types and handle test data
# Check plugin_info/0 returns all required fields
# Verify configuration schema matches init/1 expectations
```

---

**Built with precision. Designed for extensibility. Ready for production.**

*Plugin Kit Framework - Complete Third-Party Plugin Ecosystem*
*Last Updated: 2025-02-21*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)