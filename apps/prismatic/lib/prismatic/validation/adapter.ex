defmodule Prismatic.Validation.Adapter do
  @moduledoc """
  Validation Adapter Behaviour - defines interface for validation engines.

  All validation adapters (Prolog, Lean4, Nabla) must implement this behaviour.

  ## Adapter Lifecycle

  1. `init/1` - Initialize adapter with configuration
  2. `validate/2` - Execute validation with input data
  3. `health/0` - Check adapter health status
  4. `capabilities/0` - Return adapter capabilities

  ## Examples

      defmodule MyValidator do
        @behaviour Prismatic.Validation.Adapter

        @impl true
        def init(opts) do
          {:ok, %{config: opts}}
        end

        @impl true
        @spec validate(term(), term()) :: term()
        def validate(input, state) do
          {:ok, %{status: :validated, confidence: 0.95}, state}
        end

        @impl true
        @spec health() :: term()
        def health do
          {:ok, %{status: :healthy, latency_ms: 10}}
        end

        @impl true
        @spec capabilities() :: term()
        def capabilities do
          {:ok, %{
            type: :logical_consistency,
            features: [:fact_checking, :inference],
            max_complexity: :medium
          }}
        end
      end
  """

  @type state :: map()
  @type input :: map()
  @type validation_result :: %{
          required(:status) => :validated | :failed | :inconclusive,
          required(:confidence) => float(),
          optional(:details) => map(),
          optional(:execution_time_ms) => non_neg_integer(),
          optional(:artifacts) => map()
        }
  @type health_status :: %{
          required(:status) => :healthy | :degraded | :unhealthy,
          optional(:latency_ms) => non_neg_integer(),
          optional(:error_rate) => float(),
          optional(:last_check) => DateTime.t()
        }
  @type capabilities :: %{
          required(:type) => atom(),
          required(:features) => [atom()],
          optional(:max_complexity) => atom(),
          optional(:supported_inputs) => [String.t()]
        }

  @doc """
  Initialize the validation adapter with configuration options.

  ## Parameters
    * `opts` - Keyword list of configuration options

  ## Returns
    * `{:ok, state}` - Successfully initialized with state
    * `{:error, reason}` - Initialization failed
  """
  @callback init(opts :: keyword()) :: {:ok, state()} | {:error, term()}

  @doc """
  Execute validation on input data.

  ## Parameters
    * `input` - Input data to validate (map)
    * `state` - Current adapter state

  ## Returns
    * `{:ok, result, new_state}` - Validation completed successfully
    * `{:error, reason}` - Validation failed

  ## Telemetry
  Emits `[:prismatic, :validation, :adapter, :validate, :start | :stop | :exception]`
  """
  @callback validate(input(), state()) ::
              {:ok, validation_result(), state()} | {:error, term()}

  @doc """
  Check adapter health status.

  ## Returns
    * `{:ok, health_status}` - Current health status
    * `{:error, reason}` - Health check failed
  """
  @callback health() :: {:ok, health_status()} | {:error, term()}

  @doc """
  Return adapter capabilities and features.

  ## Returns
    * `{:ok, capabilities}` - Adapter capabilities
    * `{:error, reason}` - Unable to determine capabilities
  """
  @callback capabilities() :: {:ok, capabilities()} | {:error, term()}

  @optional_callbacks [health: 0, capabilities: 0]
end
