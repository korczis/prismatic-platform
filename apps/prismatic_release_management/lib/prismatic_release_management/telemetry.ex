defmodule PrismaticReleaseManagement.Telemetry do
  @moduledoc """
  Telemetry setup for release management metrics and events.

  Provides structured event emission for release operations, version management,
  changelog generation, and quality gate enforcement.
  """
  use Supervisor

  require Logger

  @doc """
  Start the telemetry supervisor.

  ## Examples

      iex> {:ok, pid} = PrismaticReleaseManagement.Telemetry.start_link([])
      iex> is_pid(pid)
      true

  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = []
    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Execute a function with timing telemetry.

  ## Parameters

  * `event` - Telemetry event name (list of atoms)
  * `metadata` - Event metadata (map)
  * `fun` - Function to execute

  ## Returns

  The result of the executed function with timing telemetry emitted.

  ## Examples

      iex> result = PrismaticReleaseManagement.Telemetry.span(
      ...>   [:release, :version, :bump],
      ...>   %{version_type: :patch},
      ...>   fn -> :ok end
      ...> )
      iex> result
      :ok

  """
  @spec span([atom()], map(), function()) :: term()
  def span(event, metadata, fun) when is_list(event) and is_map(metadata) and is_function(fun) do
    start_time = System.monotonic_time()

    try do
      result = fun.()

      duration = System.monotonic_time() - start_time
      measurements = %{duration: duration}

      :telemetry.execute(event ++ [:success], measurements, metadata)

      result
    catch
      kind, reason ->
        duration = System.monotonic_time() - start_time
        measurements = %{duration: duration}

        error_metadata = Map.merge(metadata, %{error: reason, kind: kind})
        :telemetry.execute(event ++ [:exception], measurements, error_metadata)

        :erlang.raise(kind, reason, __STACKTRACE__)
    end
  end

  @doc """
  Emit a telemetry event with measurements and metadata.

  ## Parameters

  * `event` - Telemetry event name (list of atoms)
  * `measurements` - Numeric measurements (map)
  * `metadata` - Event metadata (map)

  ## Examples

      iex> PrismaticReleaseManagement.Telemetry.emit(
      ...>   [:release, :created],
      ...>   %{version_number: 1},
      ...>   %{version: "1.0.0", type: :major}
      ...> )
      :ok

  """
  @spec emit([atom()], map(), map()) :: :ok
  def emit(event, measurements \\ %{}, metadata \\ %{})
      when is_list(event) and is_map(measurements) and is_map(metadata) do
    :telemetry.execute(event, measurements, metadata)
  end

  @doc """
  Emit a counter increment event.

  ## Parameters

  * `event` - Counter event name (list of atoms)
  * `value` - Increment value (defaults to 1)
  * `metadata` - Event metadata (map)

  ## Examples

      iex> PrismaticReleaseManagement.Telemetry.counter(
      ...>   [:release, :count],
      ...>   1,
      ...>   %{type: :patch}
      ...> )
      :ok

  """
  @spec counter([atom()], number(), map()) :: :ok
  def counter(event, value \\ 1, metadata \\ %{})
      when is_list(event) and is_number(value) and is_map(metadata) do
    measurements = %{count: value}
    :telemetry.execute(event, measurements, metadata)
  end

  @doc """
  Emit a gauge measurement event.

  ## Parameters

  * `event` - Gauge event name (list of atoms)
  * `value` - Current gauge value
  * `metadata` - Event metadata (map)

  ## Examples

      iex> PrismaticReleaseManagement.Telemetry.gauge(
      ...>   [:release, :quality_score],
      ...>   95.5,
      ...>   %{component: :changelog}
      ...> )
      :ok

  """
  @spec gauge([atom()], number(), map()) :: :ok
  def gauge(event, value, metadata \\ %{})
      when is_list(event) and is_number(value) and is_map(metadata) do
    measurements = %{value: value}
    :telemetry.execute(event, measurements, metadata)
  end

  @doc """
  Get list of all available telemetry events for release management.

  ## Returns

  List of telemetry event patterns that this system emits.

  ## Examples

      iex> events = PrismaticReleaseManagement.Telemetry.events()
      iex> [:release, :version, :bump, :success] in events
      true

  """
  @spec events() :: [[atom()]]
  def events do
    [
      # Release coordination events
      [:release, :coordination, :start],
      [:release, :coordination, :success],
      [:release, :coordination, :exception],

      # Version management events
      [:release, :version, :bump, :success],
      [:release, :version, :bump, :exception],
      [:release, :version, :current],

      # Git operations events
      [:release, :git, :commit, :success],
      [:release, :git, :commit, :exception],
      [:release, :git, :tag, :success],
      [:release, :git, :tag, :exception],
      [:release, :git, :push, :success],
      [:release, :git, :push, :exception],

      # Quality gates events
      [:release, :quality, :check, :success],
      [:release, :quality, :check, :exception],
      [:release, :quality, :gate, :passed],
      [:release, :quality, :gate, :failed],

      # Changelog events
      [:release, :changelog, :generate, :success],
      [:release, :changelog, :generate, :exception],
      [:release, :changelog, :entry, :created],

      # Metrics events
      [:release, :metrics, :collected],
      [:release, :count],
      [:release, :quality_score],
      [:release, :duration]
    ]
  end
end