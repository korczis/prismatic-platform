# Prismatic Plugin Kit

**Framework for third-party plugin development in the Prismatic Platform ecosystem.**

The Prismatic Plugin Kit provides a standardized, type-safe framework for developing plugins that integrate with the Prismatic Platform. It offers comprehensive tooling, behaviors, configuration management, and testing infrastructure to enable rapid plugin development with enterprise-grade reliability.

## 🚀 Quick Start

### 1. Generate a New Plugin

```bash
# Create a source plugin for API integration
mix prismatic.gen.plugin MyDataSource --type source --author "Your Name"

# Create a validation plugin
mix prismatic.gen.plugin EmailValidator --type validation

# Create an analysis plugin
mix prismatic.gen.plugin RiskAnalyzer --type analysis
```

### 2. Implement Your Plugin

```elixir
defmodule MyApp.Plugins.MyDataSource do
  @behaviour PrismaticPluginKit.Behaviours.Source

  def plugin_info do
    %{
      name: :my_data_source,
      version: "1.0.0",
      type: :source,
      description: "Custom data source plugin",
      author: "Your Name",
      license: "MIT",
      capabilities: [:search, :details],
      config_schema: %{
        api_key: {:string, required: true},
        timeout: {:integer, default: 30_000}
      }
    }
  end

  def init(config), do: {:ok, config}

  def search(query, options, state) do
    # Your implementation here
  end

  # ... other required callbacks
end
```

### 3. Register and Use

```elixir
# Register plugin
config = %{api_key: "***REMOVED***"}
{:ok, :my_data_source} = PrismaticPluginKit.register_plugin(MyDataSource, config)

# Execute plugin action
{:ok, result} = PrismaticPluginKit.execute_plugin(:my_data_source, :search, %{
  query: "test search",
  options: %{limit: 10}
})

# Check results
IO.puts("Found #{PluginResult.count(result)} results")
```

## 📋 Features

### Core Framework
- **Type-Safe Behaviors** - Well-defined interfaces with comprehensive contracts
- **Configuration Management** - Schema-based validation with defaults and constraints
- **Plugin Lifecycle** - Registration, initialization, execution, health monitoring, cleanup
- **Rate Limiting** - Per-plugin token bucket rate limiting
- **Health Monitoring** - Automatic health checks and failure detection
- **Telemetry Integration** - Built-in metrics and monitoring support

### Development Tools
- **Plugin Generator** - Scaffolding tools with templates for all plugin types
- **Contract Testing** - Automated behavior compliance testing
- **Configuration Validation** - Type-safe config with detailed error messages
- **Documentation** - Comprehensive guides and API documentation

### Production Ready
- **Error Handling** - Consistent error patterns across all plugins
- **Resource Management** - Proper cleanup and resource lifecycle management
- **Performance** - Optimized for high-throughput execution
- **Monitoring** - Health checks, metrics, and failure detection

## 🔌 Plugin Types

### Source Plugins
**Purpose**: Data collection from external APIs, databases, or services

**Use Cases**:
- REST API integrations
- Database connectors
- File processors
- Web scrapers

**Example**: GitHub API integration, CSV file processor, database connector

### Validation Plugins
**Purpose**: Data validation, transformation, and quality checking

**Use Cases**:
- Email validation
- Data format validation
- Business rule enforcement
- Data enrichment

**Example**: Email format validator, GDPR compliance checker, data quality scorer

### Analysis Plugins
**Purpose**: Data analysis, pattern detection, and risk assessment

**Use Cases**:
- Risk scoring algorithms
- Fraud detection
- Sentiment analysis
- Pattern recognition

**Example**: Credit risk analyzer, fraud detector, sentiment classifier

### Export Plugins
**Purpose**: Data export and formatting for external systems

**Use Cases**:
- Report generation
- File format conversion
- API data posting
- Notification systems

**Example**: PDF report generator, CSV exporter, Slack notifier

## 🧪 Testing

### Contract Testing

The Plugin Kit includes a comprehensive contract testing framework that automatically validates plugin behavior compliance:

```elixir
defmodule MyPluginTest do
  use ExUnit.Case
  use PrismaticPluginKit.ContractTest,
    behaviour: PrismaticPluginKit.Behaviours.Source,
    module: MyApp.Plugins.MyPlugin

  # Contract tests are automatically generated
end
```

### Running Tests

```bash
# Run all plugin tests
mix test

# Run with coverage
mix test --cover

# Run generated example
mix run examples/my_plugin_example.exs
```

## 🤝 Contributing

### Development Setup

1. **Clone and Setup**
   ```bash
   git clone <repository>
   cd prismatic_plugin_kit
   mix deps.get
   mix compile
   ```

2. **Run Tests**
   ```bash
   mix test
   mix test --cover
   mix credo --strict
   mix dialyzer
   ```

## 📄 License

This project is licensed under the MIT License.

---

**Built with precision. Designed for extensibility. Ready for production.**

*Plugin Kit v1.0.0 | Prismatic Platform © 2025*

**[Back to Apps Overview](../README.md)**

