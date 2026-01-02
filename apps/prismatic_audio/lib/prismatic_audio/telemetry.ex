defmodule PrismaticAudio.Telemetry do
  @moduledoc """
  Telemetry supervisor for PrismaticAudio metrics.

  Handles metric collection and reporting for:
  - STT provider latency (P50/P95)
  - Circuit breaker events
  - Provider health status
  - Error rates
  """
  use Supervisor

  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link given opts.

    iex> PrismaticAudio.Telemetry.start_link([])
    result

    iex> PrismaticAudio.Telemetry.start_link([])
    result

    iex> PrismaticAudio.Telemetry.start_link([])
    result
  """
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticAudio.Telemetry.init([])
    result

    iex> PrismaticAudio.Telemetry.init([])
    result

    iex> PrismaticAudio.Telemetry.init([])
    result
  """
  def init(_opts) do
    children = [
      # Telemetry metrics reporters would go here
      # For now, just telemetry poller for system metrics
      {:telemetry_poller, measurements: periodic_measurements(), period: 10_000}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  defp periodic_measurements do
    [
      # VM measurements
      {PrismaticAudio.Telemetry, :dispatch_system_metrics, []}
    ]
  end

  @spec dispatch_system_metrics() :: term()
  def dispatch_system_metrics do
    :telemetry.execute(
      [:prismatic_audio, :vm, :memory],
      %{total: :erlang.memory(:total), processes: :erlang.memory(:processes)},
      %{}
    )

    :telemetry.execute(
      [:prismatic_audio, :vm, :system],
      %{process_count: :erlang.system_info(:process_count)},
      %{}
    )
  end
end
