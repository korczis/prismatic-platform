# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticConvergence.Pipeline.State do
  @moduledoc """
  Pipeline state struct for the CONVERGENCE POINT pipeline.

  Tracks all data accumulated across the 7 pipeline stages along with
  timing information, errors, and configuration.

  ## Fields

  - `:id` - Unique pipeline execution identifier
  - `:domain` - Target domain being investigated
  - `:status` - Current pipeline status
  - `:current_stage` - Stage currently being executed (nil when idle/complete)
  - `:frameworks` - Compliance frameworks to assess
  - `:discovery_opts` - Options forwarded to discovery
  - `:surface` - Attack surface from DISCOVER stage
  - `:rating` - Security rating from RATE stage
  - `:compliance` - Compliance assessment from COMPLY stage
  - `:dd_case` - Due diligence case from DD_GENERATE stage
  - `:learn_targets` - LearnTarget structs from LEARN_BIND stage
  - `:api_endpoints` - API verification results from API_VERIFY stage
  - `:timings` - Duration in ms per stage
  - `:errors` - Error details per failed stage
  - `:started_at` - Monotonic time when execution began
  - `:total_duration_ms` - Total pipeline execution time in ms
  """

  @type t :: %__MODULE__{
          id: String.t(),
          domain: String.t(),
          status: :idle | :running | :completed | :failed | :partial,
          current_stage: atom() | nil,
          frameworks: [atom()],
          discovery_opts: keyword(),
          surface: term(),
          rating: term(),
          compliance: term(),
          dd_case: term(),
          learn_targets: [term()] | nil,
          api_endpoints: [map()] | nil,
          timings: %{atom() => non_neg_integer()},
          errors: %{atom() => term()},
          started_at: integer() | nil,
          total_duration_ms: non_neg_integer() | nil
        }

  @enforce_keys [:id, :domain]
  defstruct [
    :id,
    :domain,
    status: :idle,
    current_stage: nil,
    frameworks: [:nis2, :zkb],
    discovery_opts: [],
    surface: nil,
    rating: nil,
    compliance: nil,
    dd_case: nil,
    learn_targets: nil,
    api_endpoints: nil,
    timings: %{},
    errors: %{},
    started_at: nil,
    total_duration_ms: nil
  ]

  @doc """
  Creates a new pipeline state with a generated ID.

  ## Options

  - `:domain` - Target domain (required)
  - `:frameworks` - Compliance frameworks (default: `[:nis2, :zkb]`)
  - `:discovery_opts` - Discovery options (default: `[]`)

  ## Examples

      iex> state = PrismaticConvergence.Pipeline.State.new(domain: "example.com")
      iex> state.domain
      "example.com" # REAL:DOCTEST_OK - documentation/test example
      iex> state.status
      :idle
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    domain = Keyword.fetch!(opts, :domain)
    frameworks = Keyword.get(opts, :frameworks, [:nis2, :zkb])
    discovery_opts = Keyword.get(opts, :discovery_opts, [])

    %__MODULE__{
      id: generate_id(),
      domain: domain,
      frameworks: frameworks,
      discovery_opts: discovery_opts
    }
  end

  @doc """
  Records the timing for a completed stage.
  """
  @spec record_timing(t(), atom(), non_neg_integer()) :: t()
  def record_timing(%__MODULE__{} = state, stage, duration_ms) do
    %{state | timings: Map.put(state.timings, stage, duration_ms)}
  end

  @doc """
  Records an error for a failed stage.
  """
  @spec record_error(t(), atom(), term()) :: t()
  def record_error(%__MODULE__{} = state, stage, reason) do
    %{state | errors: Map.put(state.errors, stage, reason)}
  end

  @doc """
  Updates the current stage pointer.
  """
  @spec set_current_stage(t(), atom() | nil) :: t()
  def set_current_stage(%__MODULE__{} = state, stage) do
    %{state | current_stage: stage}
  end

  @doc """
  Returns true if any stages recorded errors.
  """
  @spec has_errors?(t()) :: boolean()
  def has_errors?(%__MODULE__{errors: errors}) do
    map_size(errors) > 0
  end

  @doc """
  Returns the list of stage names that failed.
  """
  @spec failed_stages(t()) :: [atom()]
  def failed_stages(%__MODULE__{errors: errors}) do
    Map.keys(errors)
  end

  @doc """
  Returns the list of stage names that succeeded.
  """
  @spec successful_stages(t()) :: [atom()]
  def successful_stages(%__MODULE__{timings: timings, errors: errors}) do
    timings
    |> Map.keys()
    |> Enum.reject(&Map.has_key?(errors, &1))
  end

  @doc """
  Serializes the state to a plain map suitable for JSON encoding.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = state) do
    %{
      id: state.id,
      domain: state.domain,
      status: state.status,
      frameworks: state.frameworks,
      has_surface: state.surface != nil,
      has_rating: state.rating != nil,
      has_compliance: state.compliance != nil,
      has_dd_case: state.dd_case != nil,
      learn_target_count: if(state.learn_targets, do: length(state.learn_targets), else: 0),
      api_endpoint_count: if(state.api_endpoints, do: length(state.api_endpoints), else: 0),
      timings: state.timings,
      errors: serialize_errors(state.errors),
      total_duration_ms: state.total_duration_ms,
      successful_stages: successful_stages(state),
      failed_stages: failed_stages(state)
    }
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  @spec generate_id() :: String.t()
  defp generate_id do
    timestamp =
      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> Calendar.strftime("%Y%m%d-%H%M%S")

    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "conv-#{timestamp}-#{random}"
  end

  @spec serialize_errors(%{atom() => term()}) :: %{atom() => String.t()}
  defp serialize_errors(errors) do
    Map.new(errors, fn {stage, reason} -> {stage, inspect(reason)} end)
  end
end
