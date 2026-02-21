defmodule PrismaticPluginKit do
  @moduledoc """
  Prismatic Plugin Kit - Framework for third-party plugin development.

  The Prismatic Plugin Kit provides a standardized framework for developing
  plugins that integrate with the Prismatic Platform ecosystem. It offers
  type-safe behaviors, configuration validation, rate limiting, health monitoring,
  and comprehensive tooling for plugin development.

  ## Features

  - **Standardized Behaviors** - Type-safe plugin interfaces with clear contracts
  - **Configuration Management** - Schema-based validation with defaults and constraints
  - **Rate Limiting** - Per-plugin token bucket rate limiting
  - **Health Monitoring** - Automatic health checks and failure detection
  - **Plugin Lifecycle** - Registration, initialization, execution, and cleanup
  - **Contract Testing** - Automated testing framework for plugin compliance
  - **Code Generation** - Scaffolding tools for rapid plugin development

  ## Quick Start

  ### 1. Create a Plugin

      defmodule MyApp.Plugins.CustomSource do
        @behaviour PrismaticPluginKit.Behaviours.Source

        def plugin_info do
          %{
            name: :my_source,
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
          # Implementation
        end

        # ... other callbacks
      end

  ### 2. Register and Use

      # Register plugin
      config = %{api_key: "***REMOVED***"}
      {:ok, :my_source} = PrismaticPluginKit.register_plugin(MySource, config)

      # Execute plugin action
      {:ok, result} = PrismaticPluginKit.execute_plugin(:my_source, :search, %{query: "test"})

  ## Plugin Types

  The framework supports multiple plugin types through specialized behaviors:

  ### Source Plugins (`PrismaticPluginKit.Behaviours.Source`)
  - Data collection from external APIs or services
  - Standardized search and details retrieval
  - Rate limiting and health monitoring
  - Example: API integrations, web scrapers, database connectors

  ### Validation Plugins (`PrismaticPluginKit.Behaviours.Validation`)
  - Data validation, transformation, and enrichment
  - Rule-based validation with confidence scoring
  - Example: Data quality checks, format validation, business rules

  ### Analysis Plugins (`PrismaticPluginKit.Behaviours.Analysis`)
  - Data analysis, pattern detection, risk assessment
  - Configurable analysis algorithms
  - Example: Risk scoring, fraud detection, sentiment analysis

  ### Export Plugins (`PrismaticPluginKit.Behaviours.Export`)
  - Data export to external systems or formats
  - Flexible formatting and delivery options
  - Example: Report generation, API integrations, file exports

  ## Configuration

      config :prismatic_plugin_kit, PrismaticPluginKit.Infrastructure.PluginManager,
        health_check_interval: 30_000,
        startup_timeout: 10_000,
        execution_timeout: 30_000,
        max_retries: 3

      config :prismatic_plugin_kit, PrismaticPluginKit.Infrastructure.RateLimiter,
        default_limits: %{
          max_tokens: 100,
          refill_rate: 10,
          refill_interval: 1000
        }

  ## Development Tools

  ### Plugin Generator

      # Generate new source plugin
      mix prismatic.gen.plugin MySource --type source

      # Generate validation plugin
      mix prismatic.gen.plugin MyValidator --type validation

  ### Contract Testing

      defmodule MyPluginTest do
        use ExUnit.Case
        use PrismaticPluginKit.ContractTest,
          behaviour: PrismaticPluginKit.Behaviours.Source,
          module: MyPlugin

        # Automatic behavior compliance tests generated
      end

  ### Development Server

      # Start development server with plugin hot-reloading
      mix prismatic.plugin.server

  ## Architecture

  ```
  PrismaticPluginKit
  ├── Behaviours/
  │   ├── Plugin (base behavior)
  │   ├── Source (data collection)
  │   ├── Validation (data validation)
  │   ├── Analysis (data analysis)
  │   └── Export (data export)
  ├── Infrastructure/
  │   ├── PluginManager (registration, lifecycle)
  │   ├── ConfigValidator (schema validation)
  │   ├── RateLimiter (token bucket)
  │   └── HealthMonitor (monitoring)
  ├── Schemas/
  │   ├── PluginResult (standardized results)
  │   └── PluginInfo (metadata)
  └── Tools/
      ├── Generator (scaffolding)
      ├── ContractTest (testing)
      └── DevServer (development)
  ```

  ## Examples

  See the `examples/` directory for complete plugin implementations:
  - `examples/source_plugin.ex` - HTTP API source plugin
  - `examples/validation_plugin.ex` - Email validation plugin
  - `examples/analysis_plugin.ex` - Risk scoring plugin
  - `examples/export_plugin.ex` - CSV export plugin

  ## Contributing

  1. Create plugin using generator: `mix prismatic.gen.plugin YourPlugin`
  2. Implement required callbacks
  3. Add comprehensive tests with contract testing
  4. Submit PR with documentation updates

  ## Links

  - **Documentation**: [hexdocs.pm/prismatic_plugin_kit](https://hexdocs.pm/prismatic_plugin_kit)
  - **Source Code**: [github.com/prismatic/plugin-kit](https://github.com/prismatic/plugin-kit)
  - **Examples**: [github.com/prismatic/plugin-examples](https://github.com/prismatic/plugin-examples)
  """

  alias PrismaticPluginKit.Infrastructure.PluginManager
  alias PrismaticPluginKit.Schemas.PluginResult

  @doc """
  Register a plugin with the framework.

  ## Parameters

  - `module` - Plugin module implementing a PrismaticPluginKit behavior
  - `config` - Configuration map (validated against plugin's schema)

  ## Returns

  - `{:ok, plugin_id}` - Plugin successfully registered
  - `{:error, reason}` - Registration failed

  ## Examples

      defmodule MySource do
        @behaviour PrismaticPluginKit.Behaviours.Source
        # ... implementation
      end

      config = %{api_key: "sk-123", timeout: 5000}
      {:ok, :my_source} = PrismaticPluginKit.register_plugin(MySource, config)
  """
  @spec register_plugin(module(), map()) :: {:ok, atom()} | {:error, term()}
  def register_plugin(module, config) do
    PluginManager.register_plugin(module, config)
  end

  @doc """
  Unregister and stop a plugin.

  ## Parameters

  - `plugin_id` - Plugin identifier returned from register_plugin/2

  ## Examples

      :ok = PrismaticPluginKit.unregister_plugin(:my_source)
  """
  @spec unregister_plugin(atom()) :: :ok | {:error, :not_found}
  def unregister_plugin(plugin_id) do
    PluginManager.unregister_plugin(plugin_id)
  end

  @doc """
  Execute a plugin action.

  ## Parameters

  - `plugin_id` - Plugin identifier
  - `action` - Action to perform (must be in plugin's capabilities)
  - `params` - Action parameters (action-specific)

  ## Returns

  - `{:ok, PluginResult.t()}` - Action executed successfully
  - `{:error, reason}` - Action failed

  ## Examples

      # Source plugin search
      {:ok, result} = PrismaticPluginKit.execute_plugin(
        :my_source,
        :search,
        %{query: "John Doe", options: %{limit: 10}}
      )

      # Validation plugin validate
      {:ok, result} = PrismaticPluginKit.execute_plugin(
        :email_validator,
        :validate,
        %{email: "user@example.com"}
      )
  """
  @spec execute_plugin(atom(), atom(), map()) :: {:ok, PluginResult.t()} | {:error, term()}
  def execute_plugin(plugin_id, action, params) do
    PluginManager.execute_plugin(plugin_id, action, params)
  end

  @doc """
  List all registered plugins.

  ## Parameters

  - `filter_status` - Optional status filter (:ready, :unhealthy, :disabled, etc.)

  ## Examples

      # All plugins
      plugins = PrismaticPluginKit.list_plugins()

      # Only healthy plugins
      ready_plugins = PrismaticPluginKit.list_plugins(:ready)
  """
  @spec list_plugins(atom() | nil) :: [map()]
  def list_plugins(filter_status \\ nil) do
    PluginManager.list_plugins(filter_status)
  end

  @doc """
  Get status and information for a specific plugin.

  ## Examples

      {:ok, info} = PrismaticPluginKit.plugin_status(:my_source)
      #=> {:ok, %{
      #     id: :my_source,
      #     status: :ready,
      #     info: %{name: :my_source, version: "1.0.0"},
      #     health_failures: 0,
      #     registered_at: ~U[2025-01-01 12:00:00Z]
      #   }}
  """
  @spec plugin_status(atom()) :: {:ok, map()} | {:error, :not_found}
  def plugin_status(plugin_id) do
    PluginManager.plugin_status(plugin_id)
  end

  @doc """
  Enable or disable a plugin.

  Disabled plugins remain registered but cannot be executed.

  ## Examples

      # Disable plugin
      :ok = PrismaticPluginKit.set_plugin_enabled(:my_source, false)

      # Re-enable plugin
      :ok = PrismaticPluginKit.set_plugin_enabled(:my_source, true)
  """
  @spec set_plugin_enabled(atom(), boolean()) :: :ok | {:error, :not_found}
  def set_plugin_enabled(plugin_id, enabled) do
    PluginManager.set_plugin_enabled(plugin_id, enabled)
  end

  @doc """
  Perform a health check on a specific plugin.

  ## Examples

      :ok = PrismaticPluginKit.health_check_plugin(:my_source)
      {:error, :api_unavailable} = PrismaticPluginKit.health_check_plugin(:failing_plugin)
  """
  @spec health_check_plugin(atom()) :: :ok | {:error, term()}
  def health_check_plugin(plugin_id) do
    PluginManager.health_check_plugin(plugin_id)
  end
end
