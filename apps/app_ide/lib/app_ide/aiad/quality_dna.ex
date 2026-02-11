defmodule AppIde.AIAD.QualityDNA do
  @moduledoc """
  Monitors and provides access to the Quality DNA state.

  Reads `.claude/quality-dna/current-state.json` and provides a live view
  of the platform's quality health. Broadcasts updates via PubSub when
  the quality state changes.

  ## Quality Metrics

  - `quality_score` - Overall quality score (0-100)
  - `enforcement_level` - Current enforcement level (optimal/warning/critical/emergency)
  - `emergency_blocks_active` - Whether emergency blocks are active
  - `check_count` - Number of checks performed
  - `auto_evolution_count` - Number of auto-evolution cycles

  ## Usage

      # Get current quality state
      AppIde.AIAD.QualityDNA.current_state()

      # Get just the score
      AppIde.AIAD.QualityDNA.quality_score()

      # Check if quality is at risk
      AppIde.AIAD.QualityDNA.at_risk?()
  """

  use GenServer

  require Logger

  @quality_dna_path ".claude/quality-dna/current-state.json"
  @check_interval_ms 30_000

  @type quality_state :: %{
          quality_score: non_neg_integer(),
          enforcement_level: String.t(),
          emergency_blocks_active: boolean(),
          check_count: non_neg_integer(),
          auto_evolution_count: non_neg_integer(),
          last_check: DateTime.t() | nil,
          generated_at: String.t() | nil,
          guardian_version: String.t() | nil,
          platform_state: map()
        }

  # -------------------------------------------------------------------------
  # Client API
  # -------------------------------------------------------------------------

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Returns the current quality DNA state.
  """
  @spec current_state() :: quality_state()
  def current_state do
    GenServer.call(__MODULE__, :current_state)
  end

  @doc """
  Returns the current quality score (0-100).
  """
  @spec quality_score() :: non_neg_integer()
  def quality_score do
    current_state().quality_score
  end

  @doc """
  Returns true if quality is at risk (below 98).
  """
  @spec at_risk?() :: boolean()
  def at_risk? do
    quality_score() < 98
  end

  @doc """
  Forces a reload of the quality DNA state from disk.
  """
  @spec reload() :: :ok
  def reload do
    GenServer.cast(__MODULE__, :reload)
  end

  # -------------------------------------------------------------------------
  # Server callbacks
  # -------------------------------------------------------------------------

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(opts) do
    project_root = Keyword.get(opts, :project_root, default_project_root())

    state = %{
      project_root: project_root,
      quality_state: default_quality_state(),
      last_loaded: nil
    }

    # Load initial state
    state = load_quality_state(state)

    # Schedule periodic checks
    schedule_check()

    Logger.info(
      "[AppIde.AIAD.QualityDNA] Initialized. Quality score: #{state.quality_state.quality_score}"
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:current_state, _from, state) do
    {:reply, state.quality_state, state}
  end

  @impl true
  def handle_cast(:reload, state) do
    state = load_quality_state(state)
    broadcast_quality_update(state.quality_state)
    {:noreply, state}
  end

  @impl true
  def handle_info(:check, state) do
    old_score = state.quality_state.quality_score
    state = load_quality_state(state)
    new_score = state.quality_state.quality_score

    if old_score != new_score do
      broadcast_quality_update(state.quality_state)
    end

    schedule_check()
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # -------------------------------------------------------------------------
  # Private functions
  # -------------------------------------------------------------------------

  defp load_quality_state(state) do
    file_path = Path.join(state.project_root, @quality_dna_path)

    case File.read(file_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} ->
            quality_state = %{
              quality_score: Map.get(data, "quality_score", 0),
              enforcement_level: Map.get(data, "enforcement_level", "unknown"),
              emergency_blocks_active: Map.get(data, "emergency_blocks_active", false),
              check_count: Map.get(data, "check_count", 0),
              auto_evolution_count: Map.get(data, "auto_evolution_count", 0),
              last_check: parse_datetime(Map.get(data, "last_check")),
              generated_at: Map.get(data, "generated_at"),
              guardian_version: Map.get(data, "guardian_version"),
              platform_state: Map.get(data, "platform_state", %{})
            }

            %{state | quality_state: quality_state, last_loaded: DateTime.utc_now()}

          {:error, reason} ->
            Logger.warning(
              "[AppIde.AIAD.QualityDNA] Failed to parse quality DNA: #{inspect(reason)}"
            )

            state
        end

      {:error, reason} ->
        Logger.debug(
          "[AppIde.AIAD.QualityDNA] Quality DNA file not found: #{inspect(reason)}"
        )

        state
    end
  end

  defp parse_datetime(nil), do: nil

  defp parse_datetime(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _offset} -> dt
      _ -> nil
    end
  end

  defp default_quality_state do
    %{
      quality_score: 0,
      enforcement_level: "unknown",
      emergency_blocks_active: false,
      check_count: 0,
      auto_evolution_count: 0,
      last_check: nil,
      generated_at: nil,
      guardian_version: nil,
      platform_state: %{}
    }
  end

  defp broadcast_quality_update(quality_state) do
    Phoenix.PubSub.broadcast(
      AppIde.PubSub,
      "aiad:quality",
      {:quality_dna_updated, quality_state}
    )
  rescue
    _ -> :ok
  end

  defp schedule_check do
    Process.send_after(self(), :check, @check_interval_ms)
  end

  defp default_project_root do
    Application.get_env(:app_ide, :aiad_project_root, File.cwd!())
  end
end
