defmodule PrismaticPluginKit.Behaviours.Plugin do
  @moduledoc """
  Core behavior for all Prismatic plugins.

  This behavior provides a standardized interface for third-party plugin development,
  ensuring consistent API, lifecycle management, configuration, and error handling
  across all plugin types.

  ## Plugin Types

  - **Source Plugins**: Data collection from external APIs or services
  - **Validation Plugins**: Data validation, transformation, and enrichment
  - **Analysis Plugins**: Data analysis, pattern detection, risk assessment
  - **Export Plugins**: Data export to external systems or formats
  - **Custom Plugins**: Domain-specific functionality

  ## Implementing a Plugin

      defmodule MyApp.Plugins.CustomSource do
        @behaviour PrismaticPluginKit.Behaviours.Plugin

        alias PrismaticPluginKit.Schemas.PluginResult

        @impl true
        def plugin_info do
          %{
            name: :my_custom_source,
            version: "1.0.0",
            type: :source,
            description: "Custom data source plugin",
            author: "Your Name",
            license: "MIT",
            capabilities: [:search, :details],
            config_schema: %{
              api_key: {:string, required: true},
              base_url: {:string, default: "https://api.example.com"},
              timeout: {:integer, default: 30_000}
            }
          }
        end

        @impl true
        def init(config) do
          api_key = Map.fetch!(config, :api_key)
          base_url = Map.get(config, :base_url, "https://api.example.com")
          timeout = Map.get(config, :timeout, 30_000)

          state = %{
            api_key: api_key,
            base_url: base_url,
            timeout: timeout,
            client: HTTPoison.start()
          }

          {:ok, state}
        end

        @impl true
        def execute(action, params, state) do
          case action do
            :search ->
              search(params[:query], params[:options] || [], state)

            :details ->
              get_details(params[:id], params[:options] || [], state)

            _ ->
              {:error, {:unsupported_action, action}}
          end
        end

        @impl true
        def health_check(state) do
          case api_ping(state.api_key) do
            {:ok, %{status: "healthy"}} -> :ok
            _ -> {:error, :api_unavailable}
          end
        end

        @impl true
        def terminate(_reason, _state) do
          # Cleanup resources like connections, files, etc.
          :ok
        end

        defp search(query, options, state) do
          # Implementation
          results = perform_search(query, options, state)

          {:ok, %PluginResult{
            action: :search,
            data: results,
            metadata: %{
              query: query,
              count: length(results),
              timestamp: DateTime.utc_now()
            }
          }}
        end
      end

  ## Configuration Schema

  Plugins must define their configuration schema in `plugin_info/0`:

      config_schema: %{
        api_key: {:string, required: true},
        base_url: {:string, default: "https://api.example.com"},
        timeout: {:integer, default: 30_000, min: 1000, max: 60_000},
        enabled: {:boolean, default: true}
      }

  ## Error Handling

  Standard error reasons:
  - `:not_found` - Resource not found
  - `:rate_limited` - Rate limit exceeded
  - `:timeout` - Request timeout
  - `:invalid_config` - Invalid configuration
  - `:api_unavailable` - External API unavailable
  - `{:validation_error, field, reason}` - Configuration validation failed
  - `{:api_error, status, message}` - External API error
  - `{:unsupported_action, action}` - Action not supported by plugin

  ## Plugin Lifecycle

  1. **Registration** - Plugin is discovered and registered
  2. **Validation** - Configuration schema is validated
  3. **Initialization** - `init/1` is called with validated config
  4. **Execution** - `execute/3` is called for actions
  5. **Health Monitoring** - `health_check/1` called periodically
  6. **Termination** - `terminate/2` called on shutdown

  ## Telemetry Events

  Plugins should emit telemetry events for monitoring:

      :telemetry.execute(
        [:prismatic, :plugin, :execute],
        %{duration: duration, result_count: count},
        %{plugin: plugin_name(), action: action, result: :success}
      )

  ## Testing

  Use contract testing framework:

      defmodule MyPluginTest do
        use ExUnit.Case
        use PrismaticPluginKit.ContractTest,
          behaviour: PrismaticPluginKit.Behaviours.Plugin,
          module: MyPlugin

        # Additional plugin-specific tests
      end
  """

  alias PrismaticPluginKit.Schemas.PluginResult

  @typedoc "Plugin name identifier"
  @type plugin_name :: atom()

  @typedoc "Plugin version string"
  @type version :: String.t()

  @typedoc "Plugin type classification"
  @type plugin_type :: :source | :validation | :analysis | :export | :custom

  @typedoc "Plugin action identifier"
  @type action :: atom()

  @typedoc "Action parameters"
  @type params :: map()

  @typedoc "Plugin state"
  @type state :: term()

  @typedoc "Plugin configuration"
  @type config :: map()

  @typedoc "Plugin information"
  @type plugin_info :: %{
          name: plugin_name(),
          version: version(),
          type: plugin_type(),
          description: String.t(),
          author: String.t(),
          license: String.t(),
          capabilities: [atom()],
          config_schema: map()
        }

  @typedoc "Error reason"
  @type error_reason ::
          :not_found
          | :rate_limited
          | :timeout
          | :invalid_config
          | :api_unavailable
          | {:validation_error, atom(), String.t()}
          | {:api_error, integer(), String.t()}
          | {:unsupported_action, atom()}
          | term()

  @doc """
  Returns plugin metadata and configuration schema.

  This callback provides essential information about the plugin including its
  name, version, capabilities, and configuration requirements.

  ## Returns

  Map with the following keys:
  - `:name` - Unique plugin identifier (atom)
  - `:version` - Semantic version string
  - `:type` - Plugin type classification
  - `:description` - Human-readable description
  - `:author` - Plugin author/maintainer
  - `:license` - License identifier (e.g., "MIT", "Apache-2.0")
  - `:capabilities` - List of supported actions
  - `:config_schema` - Configuration validation schema

  ## Examples

      def plugin_info do
        %{
          name: :my_plugin,
          version: "1.2.3",
          type: :source,
          description: "Custom data source plugin",
          author: "John Doe <john@example.com>",
          license: "MIT",
          capabilities: [:search, :details, :health_check],
          config_schema: %{
            api_key: {:string, required: true},
            timeout: {:integer, default: 30_000}
          }
        }
      end
  """
  @callback plugin_info() :: plugin_info()

  @doc """
  Initialize plugin with validated configuration.

  Called once during plugin startup after configuration validation.
  Use this to set up API clients, validate credentials, prepare caches,
  or perform any other initialization tasks.

  ## Parameters

  - `config` - Validated configuration map based on config_schema

  ## Returns

  - `{:ok, state}` - Successful initialization with plugin state
  - `{:error, reason}` - Initialization failed

  ## Examples

      def init(config) do
        api_key = Map.fetch!(config, :api_key)
        timeout = Map.get(config, :timeout, 30_000)

        case validate_api_key(api_key) do
          :ok ->
            state = %{api_key: api_key, timeout: timeout}
            {:ok, state}

          {:error, reason} ->
            {:error, {:invalid_credentials, reason}}
        end
      end
  """
  @callback init(config()) :: {:ok, state()} | {:error, error_reason()}

  @doc """
  Execute a plugin action with given parameters.

  This is the main entry point for plugin functionality. The action parameter
  determines what operation to perform, and params provide action-specific data.

  ## Parameters

  - `action` - Action identifier (must be in capabilities list)
  - `params` - Action parameters (action-specific)
  - `state` - Plugin state from init/1

  ## Returns

  - `{:ok, PluginResult.t()}` - Successful execution with results
  - `{:error, reason}` - Execution failed

  ## Examples

      def execute(:search, %{query: "John Doe"}, state) do
        results = perform_search("John Doe", state)

        {:ok, %PluginResult{
          action: :search,
          data: results,
          metadata: %{count: length(results)}
        }}
      end
  """
  @callback execute(action(), params(), state()) ::
              {:ok, PluginResult.t()} | {:error, error_reason()}

  @doc """
  Perform health check on the plugin.

  Called periodically to verify plugin is operational. Should check:
  - External API connectivity
  - Authentication status
  - Resource availability
  - Rate limit headroom

  ## Parameters

  - `state` - Current plugin state

  ## Returns

  - `:ok` - Plugin is healthy
  - `{:error, reason}` - Plugin is unhealthy

  ## Examples

      def health_check(state) do
        case api_ping(state.api_key) do
          {:ok, %{status: "healthy"}} -> :ok
          _ -> {:error, :api_unavailable}
        end
      end
  """
  @callback health_check(state()) :: :ok | {:error, error_reason()}

  @doc """
  Clean up plugin resources on termination.

  Called when plugin is being shut down. Use this to:
  - Close connections
  - Clean up temporary files
  - Save state if needed
  - Release resources

  ## Parameters

  - `reason` - Termination reason (:normal, :shutdown, {:shutdown, term()}, or term())
  - `state` - Current plugin state

  ## Returns

  - `:ok` - Always return :ok

  ## Examples

      def terminate(_reason, state) do
        HTTPoison.stop(state.client)
        File.rm_rf!(state.temp_dir)
        :ok
      end
  """
  @callback terminate(term(), state()) :: :ok
end
