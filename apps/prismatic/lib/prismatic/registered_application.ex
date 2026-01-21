defmodule Prismatic.RegisteredApplication do
  @moduledoc """
  Behaviour for applications that register with the ApplicationRegistry.

  This behaviour defines the contract for applications to participate in the
  unified application registration system with MCP/Blackboard synchronization.

  ## Purpose

  The RegisteredApplication behaviour enables:
  - Automatic application discovery and registration
  - Standardized health monitoring across all applications
  - Integration with MCP (Model Context Protocol) coordination
  - Blackboard knowledge sharing for agent collaboration
  - Centralized application lifecycle management

  ## Example Implementation

      defmodule MyApp do
        @behaviour Prismatic.RegisteredApplication

        @impl true
        @spec registration_metadata() :: term()
        def registration_metadata do
          %{
            name: :my_app,
            display_name: "My Application",
            version: "1.0.0",
            description: "Production application for X",
            category: :core,
            dependencies: [:database, :cache],
            tags: ["production", "critical"],
            capabilities: ["data_processing", "analytics"]
          }
        end

        @impl true
        @spec health_check() :: term()
        def health_check do
          case check_database_connection() do
            :ok -> {:ok, %{status: :healthy, latency_ms: 5}}
            {:error, reason} -> {:error, reason}
          end
        end

        @impl true
        @spec application_metadata() :: term()
        def application_metadata do
          %{
            processes: Process.list() |> length(),
            memory_mb: :erlang.memory(:total) / 1_024 / 1_024,
            uptime_seconds: System.monotonic_time(:second),
            environment: Application.get_env(:my_app, :environment)
          }
        end

        @impl true
        @spec telemetry_events() :: term()
        def telemetry_events do
          [
            [:my_app, :request, :start],
            [:my_app, :request, :stop],
            [:my_app, :request, :exception],
            [:my_app, :worker, :processing]
          ]
        end
      end

  ## Callback Documentation

  ### registration_metadata/0

  Returns static registration metadata for the application.

  **Required Fields**:
  - `:name` (atom) - Unique application identifier
  - `:display_name` (string) - Human-readable application name
  - `:version` (string) - Semantic version (e.g., "1.2.3")
  - `:description` (string) - Brief description of application purpose

  **Optional Fields**:
  - `:category` (atom) - Application category (`:core`, `:infrastructure`, `:service`, `:worker`)
  - `:dependencies` (list of atoms) - Other applications this app depends on
  - `:tags` (list of strings) - Classification tags
  - `:capabilities` (list of strings) - What this application can do
  - `:contact` (map) - Contact information (%{team: "...", email: "..."})
  - `:repository` (string) - Source code repository URL

  ### health_check/0

  Performs a health check and returns current application status.

  **Return Values**:
  - `{:ok, metadata}` - Application is healthy with optional metadata
  - `{:error, reason}` - Application is unhealthy with error description

  **Metadata Fields** (when healthy):
  - `:status` - Health status (`:healthy`, `:degraded`, `:unhealthy`)
  - `:latency_ms` - Health check latency in milliseconds
  - `:details` - Additional diagnostic information

  Health checks should:
  - Complete quickly (< 100ms recommended)
  - Check critical dependencies (database, cache, external services)
  - Return detailed error information for debugging
  - Be idempotent and safe to call frequently

  ### application_metadata/0

  Returns dynamic runtime metadata about the application.

  **Common Fields**:
  - `:processes` - Number of running processes
  - `:memory_mb` - Memory usage in megabytes
  - `:uptime_seconds` - Seconds since application start
  - `:connections` - Number of active connections
  - `:queue_size` - Size of internal work queues
  - `:throughput` - Requests/operations per second
  - `:error_rate` - Error rate percentage

  This metadata is collected periodically and used for:
  - System monitoring dashboards
  - Performance analysis
  - Capacity planning
  - Alerting and notifications

  ### telemetry_events/0

  Returns list of telemetry event names this application emits.

  **Event Format**: `[:app_name, :component, :event_type]`

  **Standard Event Types**:
  - `:start` - Operation started
  - `:stop` - Operation completed successfully
  - `:exception` - Operation failed with exception
  - `:processing` - Ongoing processing status

  Telemetry events enable:
  - Real-time performance monitoring
  - Error tracking and alerting
  - SLA compliance verification
  - Distributed tracing

  ## Integration with MCP/Blackboard

  Applications implementing this behaviour automatically integrate with:

  1. **MCP (Model Context Protocol)**:
     - Application state published to MCP coordination layer
     - Health status synchronized with MCP server
     - Integration with Claude instance coordination

  2. **Blackboard Architecture**:
     - Application metadata posted as blackboard frames
     - Health events trigger blackboard updates
     - Knowledge sources can query application status

  3. **Telemetry Aggregation**:
     - Automatic attachment to telemetry events
     - Metrics collection and aggregation
     - Real-time dashboard updates

  ## Registration Process

  1. Application starts and calls `ApplicationRegistry.register/1`
  2. Registry validates registration metadata
  3. Health monitor begins periodic health checks
  4. Initial state synchronized to MCP/Blackboard
  5. Telemetry events attached for monitoring
  6. Registration confirmed and application marked active

  ## Lifecycle Events

  - **:registered** - Application successfully registered
  - **:health_changed** - Health status changed (healthy → degraded)
  - **:metadata_updated** - Runtime metadata updated
  - **:dependency_failed** - Required dependency failed health check
  - **:unregistered** - Application unregistered (shutdown)

  ## Best Practices

  ### Health Checks
  - Keep checks fast (< 100ms)
  - Check actual critical paths (database queries, API calls)
  - Return detailed error information
  - Implement graceful degradation

  ### Metadata
  - Update metadata frequently (every 5-10 seconds)
  - Include actionable diagnostic information
  - Track key performance indicators
  - Avoid expensive computations

  ### Dependencies
  - List all critical dependencies
  - Verify dependencies are registered
  - Handle missing dependencies gracefully
  - Implement retry logic for transient failures

  ### Telemetry
  - Emit events at key operation boundaries
  - Include relevant context in event metadata
  - Use consistent event naming conventions
  - Keep event payloads lean

  ## Error Handling

  Health checks and metadata collection should handle errors gracefully:

      @spec health_check() :: term()
      def health_check do
        try do
          # Check critical dependencies
          :ok = Database.ping()
          :ok = Cache.ping()

          {:ok, %{status: :healthy, latency_ms: 10}}
        rescue
          e -> {:error, Exception.message(e)}
        end
      end

  ## Testing

  Test your registered application implementation:

      defmodule MyAppTest do
        use ExUnit.Case

        test "registration metadata is valid" do
          metadata = MyApp.registration_metadata()

          assert is_atom(metadata.name)
          assert is_binary(metadata.version)
          assert metadata.version =~ ~r/\d+\.\d+\.\d+/
        end

        test "health check completes quickly" do
          {time, result} = :timer.tc(&MyApp.health_check/0)

          assert time < 100_000  # < 100ms
          assert match?({:ok, _} | {:error, _}, result)
        end

        test "application metadata includes required fields" do
          metadata = MyApp.application_metadata()

          assert is_number(metadata.processes)
          assert is_number(metadata.memory_mb)
        end

        test "telemetry events use valid format" do
          events = MyApp.telemetry_events()

          Enum.each(events, fn event ->
            assert is_list(event)
            assert Enum.count(event) >= 2
          end)
        end
      end
  """

  @type registration_metadata :: %{
          required(:name) => atom(),
          required(:display_name) => String.t(),
          required(:version) => String.t(),
          required(:description) => String.t(),
          optional(:category) => :core | :infrastructure | :service | :worker,
          optional(:dependencies) => [atom()],
          optional(:tags) => [String.t()],
          optional(:capabilities) => [String.t()],
          optional(:contact) => map(),
          optional(:repository) => String.t()
        }

  @type health_status :: :healthy | :degraded | :unhealthy
  @type health_result :: {:ok, health_metadata()} | {:error, term()}
  @type health_metadata :: %{
          required(:status) => health_status(),
          optional(:latency_ms) => non_neg_integer(),
          optional(:details) => map()
        }

  @type application_metadata :: %{
          optional(:processes) => non_neg_integer(),
          optional(:memory_mb) => float(),
          optional(:uptime_seconds) => non_neg_integer(),
          optional(:connections) => non_neg_integer(),
          optional(:queue_size) => non_neg_integer(),
          optional(:throughput) => float(),
          optional(:error_rate) => float()
        }

  @type telemetry_event :: [atom()]

  @doc """
  Returns static registration metadata for this application.

  Must include at minimum: name, display_name, version, description.
  See module documentation for all available fields.
  """
  @callback registration_metadata() :: registration_metadata()

  @doc """
  Performs a health check and returns current application status.

  Should complete quickly (< 100ms) and check critical dependencies.
  Returns {:ok, metadata} if healthy, {:error, reason} if unhealthy.
  """
  @callback health_check() :: health_result()

  @doc """
  Returns dynamic runtime metadata about the application.

  Called periodically to gather system metrics and performance data.
  Should be lightweight and complete quickly.
  """
  @callback application_metadata() :: application_metadata()

  @doc """
  Returns list of telemetry event names this application emits.

  Used for automatic telemetry attachment and monitoring.
  Events should follow format: [:app_name, :component, :event_type]
  """
  @callback telemetry_events() :: [telemetry_event()]

  @optional_callbacks [application_metadata: 0, telemetry_events: 0]

  @doc """
  Validates registration metadata conforms to required schema.

  Returns :ok if valid, {:error, reason} if invalid.
  """
  @spec validate_registration_metadata(map()) :: :ok | {:error, String.t()}
  def validate_registration_metadata(metadata) do
    with :ok <- validate_required_field(metadata, :name, &is_atom/1),
         :ok <- validate_required_field(metadata, :display_name, &is_binary/1),
         :ok <- validate_required_field(metadata, :version, &is_binary/1),
         :ok <- validate_required_field(metadata, :description, &is_binary/1),
         :ok <- validate_version_format(Map.get(metadata, :version)) do
      :ok
    end
  end

  @doc """
  Validates health check result conforms to expected format.

  Returns :ok if valid, {:error, reason} if invalid.
  """
  @spec validate_health_result(term()) :: :ok | {:error, String.t()}
  def validate_health_result({:ok, metadata}) when is_map(metadata) do
    case Map.get(metadata, :status) do
      status when status in [:healthy, :degraded, :unhealthy] -> :ok
      nil -> {:error, "Health result missing :status field"}
      invalid -> {:error, "Invalid health status: #{inspect(invalid)}"}
    end
  end

  def validate_health_result({:error, _reason}), do: :ok

  @spec validate_health_result(term()) :: :ok | {:error, term()}
  def validate_health_result(invalid) do
    {:error, "Invalid health result format: #{inspect(invalid)}"}
  end

  # Private validation helpers

  defp validate_required_field(metadata, field, validator) do
    case Map.get(metadata, field) do
      nil ->
        {:error, "Missing required field: #{field}"}

      value ->
        if validator.(value) do
          :ok
        else
          {:error, "Invalid type for field #{field}: #{inspect(value)}"}
        end
    end
  end

  defp validate_version_format(version) when is_binary(version) do
    if version =~ ~r/^\d+\.\d+\.\d+/ do
      :ok
    else
      {:error, "Version must follow semantic versioning (e.g., '1.2.3')"}
    end
  end

  defp validate_version_format(_), do: {:error, "Version must be a string"}
end
