defmodule PrismaticHealth.Checker do
  @moduledoc """
  Behavior for health check implementations.

  Health checkers must implement a single callback that returns health status
  with detailed information about the component being monitored.

  ## Implementation Guidelines
  1. Always return within reasonable time (< 5 seconds default)
  2. Use {:ok, status, data} or {:error, reason} patterns
  3. Provide meaningful error messages for debugging
  4. Include relevant metrics in the data map
  5. Handle all error cases gracefully
  6. Never crash or raise exceptions

  ## Status Levels
  - `:healthy` - Component operating normally
  - `:degraded` - Component functional but suboptimal
  - `:unhealthy` - Component not functioning properly
  - `:unknown` - Unable to determine status

  ## Example Implementation

      defmodule MyChecker do
        @behaviour PrismaticHealth.Checker

        @impl true
        def health_check(opts) do
          try do
            case check_my_component(opts) do
              {:ok, metrics} ->
                status = determine_status(metrics)
                {:ok, status, %{metrics: metrics, timestamp: DateTime.utc_now()}}

              {:error, reason} ->
                {:error, reason}
            end
          rescue
            error ->
              {:error, {:exception, Exception.message(error)}}
          end
        end
      end
  """

  @type health_status :: :healthy | :unhealthy | :degraded | :unknown
  @type check_result :: {:ok, health_status(), map()} | {:error, term()}

  @doc """
  Perform a health check for this component.

  ## Parameters
  - `opts` - Configuration options for the health check

  ## Returns
  - `{:ok, status, data}` - Health check successful with status and metadata
  - `{:error, reason}` - Health check failed with error reason

  ## Requirements
  - MUST complete within 5 seconds (or configured timeout)
  - MUST NOT raise exceptions or crash
  - MUST return valid status atom
  - SHOULD include relevant metrics in data map
  """
  @callback health_check(opts :: keyword()) :: check_result()

  @doc """
  Validates that a module properly implements the Checker behavior.
  """
  @spec validate_implementation(module()) :: :ok | {:error, term()}
  def validate_implementation(module) do
    case Code.ensure_loaded(module) do
      {:module, ^module} ->
        if function_exported?(module, :health_check, 1) do
          # Test with empty opts to ensure basic functionality
          try do
            case apply(module, :health_check, [[]]) do
              {:ok, status, data} when status in [:healthy, :unhealthy, :degraded, :unknown]
                                   and is_map(data) ->
                :ok

              {:error, _reason} ->
                :ok  # Error is acceptable for validation

              invalid ->
                {:error, {:invalid_return_value, invalid}}
            end
          rescue
            error ->
              {:error, {:validation_exception, Exception.message(error)}}
          catch
            kind, error ->
              {:error, {:validation_error, {kind, error}}}
          end
        else
          {:error, :missing_health_check_callback}
        end

      {:error, reason} ->
        {:error, {:module_load_failed, reason}}
    end
  end

  @doc """
  Helper function to normalize status values to valid atoms.
  """
  @spec normalize_status(term()) :: health_status()
  def normalize_status(status) do
    case status do
      :healthy -> :healthy
      :unhealthy -> :unhealthy
      :degraded -> :degraded
      :unknown -> :unknown
      "healthy" -> :healthy
      "unhealthy" -> :unhealthy
      "degraded" -> :degraded
      "unknown" -> :unknown
      true -> :healthy
      false -> :unhealthy
      nil -> :unknown
      _ -> :unknown
    end
  end

  @doc """
  Helper function to create standardized health check data.
  """
  @spec create_health_data(map()) :: map()
  def create_health_data(base_data) when is_map(base_data) do
    Map.merge(%{
      timestamp: DateTime.utc_now(),
      checker_version: "1.0.0"
    }, base_data)
  end

  def create_health_data(_), do: %{
    timestamp: DateTime.utc_now(),
    checker_version: "1.0.0",
    error: "invalid_data_format"
  }

  @doc """
  Helper to create a standard error result.
  """
  @spec error_result(term()) :: {:error, term()}
  def error_result(reason) do
    {:error, reason}
  end

  @doc """
  Helper to create a standard success result.
  """
  @spec success_result(health_status(), map()) :: {:ok, health_status(), map()}
  def success_result(status, data) when is_map(data) do
    normalized_status = normalize_status(status)
    enhanced_data = create_health_data(data)
    {:ok, normalized_status, enhanced_data}
  end

  def success_result(status, _invalid_data) do
    normalized_status = normalize_status(status)
    {:ok, normalized_status, create_health_data(%{error: "invalid_data_provided"})}
  end
end
