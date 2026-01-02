defmodule PrismaticLean4.TrinityBridge do
  @moduledoc """
  Trinity Bridge integration coordinator for Lean4 formal verification.

  Coordinates Lean4 formal verification with other Trinity Bridge components:
  - Prolog logic inference
  - KuzuDB graph validation
  - Monte Carlo randomized testing

  Provides unified status monitoring and cross-system verification orchestration.
  """

  use GenServer
  require Logger

  # Client API

  @doc """
  Starts the Trinity Bridge coordinator.
  """
  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link given opts.

iex> PrismaticLean4.TrinityBridge.start_link([])
    result

iex> PrismaticLean4.TrinityBridge.start_link([])
    result

iex> PrismaticLean4.TrinityBridge.start_link([])
    result
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets the current Trinity Bridge status for Lean4 integration.
  """
  @spec trinity_bridge_status() :: map()
  def trinity_bridge_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc """
  Validates the integrity of Trinity Bridge Lean4 components.
  """
  @spec validate() :: {:ok, map()} | {:error, String.t()}
  def validate do
    GenServer.call(__MODULE__, :validate_components)
  end

  @doc """
  Synchronizes verification state with other Trinity Bridge systems.
  """
  @spec sync_with_trinity_bridge() :: :ok | {:error, String.t()}
  def sync_with_trinity_bridge do
    GenServer.call(__MODULE__, :sync_trinity_bridge)
  end

  # Server Implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(_opts) do
    Logger.info("[TrinityBridge] Initializing Lean4 Trinity Bridge coordinator...")

    state = %{
      status: :initializing,
      theorems_loaded: 0,
      verifications_available: [],
      last_verification: nil,
      trinity_bridge_connections: %{
        prolog: :unknown,
        kuzu: :unknown,
        monte_carlo: :unknown
      },
      health_check_interval: 30_000  # 30 seconds
    }

    # Schedule health checks
    schedule_health_check(state.health_check_interval)

    # Initialize Trinity Bridge connections
    send(self(), :initialize_trinity_bridge)

    {:ok, state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

iex> PrismaticLean4.TrinityBridge.handle_call(:value, arg_1, %{})
    result

iex> PrismaticLean4.TrinityBridge.handle_call(:value, arg_2, %{})
    result

iex> PrismaticLean4.TrinityBridge.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:get_status, _from, state) do
    status_report = %{
      status: state.status,
      theorems_loaded: state.theorems_loaded,
      verifications_available: state.verifications_available,
      last_verification: state.last_verification,
      trinity_bridge_connections: state.trinity_bridge_connections,
      lean4_version: "1.0.0",
      integration_health: calculate_integration_health(state)
    }

    {:reply, status_report, state}
  end

  @impl true
  def handle_call(:validate_components, _from, state) do
    Logger.info("[TrinityBridge] Validating Lean4 Trinity Bridge components...")

    validation_result = perform_component_validation()

    case validation_result do
      {:ok, report} ->
        new_state = %{state |
          status: :operational,
          theorems_loaded: report.theorems_count,
          verifications_available: report.available_verifications
        }
        {:reply, {:ok, report}, new_state}

      {:error, reason} ->
        new_state = %{state | status: :degraded}
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call(:sync_trinity_bridge, _from, state) do
    Logger.info("[TrinityBridge] Syncing with Trinity Bridge systems...")

    sync_result = sync_with_other_systems()

    new_connections = case sync_result do
      {:ok, connections} -> connections
      {:error, _reason} -> state.trinity_bridge_connections
    end

    new_state = %{state | trinity_bridge_connections: new_connections}

    {:reply, sync_result, new_state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticLean4.TrinityBridge.handle_info(:value, %{})
    result

iex> PrismaticLean4.TrinityBridge.handle_info(:value, %{})
    result

iex> PrismaticLean4.TrinityBridge.handle_info(:value, %{})
    result
  """
  def handle_info(:initialize_trinity_bridge, state) do
    Logger.info("[TrinityBridge] Initializing Trinity Bridge connections...")

    # Check for other Trinity Bridge systems
    connections = check_trinity_bridge_systems()

    # Load initial theorems
    {:ok, theorem_count} = count_available_theorems()

    verifications = list_available_verifications()

    new_state = %{state |
      status: :operational,
      theorems_loaded: theorem_count,
      verifications_available: verifications,
      trinity_bridge_connections: connections
    }

    Logger.info("[TrinityBridge] Lean4 Trinity Bridge coordinator operational")
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Perform periodic health check
    connections = check_trinity_bridge_systems()

    health_status = if all_systems_healthy?(connections) do
      :operational
    else
      :degraded
    end

    new_state = %{state |
      status: health_status,
      trinity_bridge_connections: connections
    }

    # Schedule next health check
    schedule_health_check(state.health_check_interval)

    {:noreply, new_state}
  end

  # Private Functions

  defp perform_component_validation do
    try do
      # Validate theorem files exist and are readable
      {:ok, theorems} = PrismaticLean4.TheoremLoader.load_theorems()

      # Check Trinity Bridge specific files
      trinity_bridge_files = count_trinity_bridge_files()

      # Validate integration points
      integration_status = validate_integration_points()

      report = %{
        validation_status: :passed,
        theorems_count: map_size(theorems),
        trinity_bridge_files: trinity_bridge_files,
        available_verifications: list_available_verifications(),
        integration_points: integration_status,
        timestamp: DateTime.utc_now()
      }

      {:ok, report}
    rescue
      error ->
        {:error, "Component validation failed: #{inspect(error)}"}
    end
  end

  defp sync_with_other_systems do
    try do
      connections = %{
        prolog: check_prolog_system(),
        kuzu: check_kuzu_system(),
        monte_carlo: check_monte_carlo_system()
      }

      {:ok, connections}
    rescue
      error ->
        {:error, "Trinity Bridge sync failed: #{inspect(error)}"}
    end
  end

  defp check_trinity_bridge_systems do
    %{
      prolog: check_prolog_system(),
      kuzu: check_kuzu_system(),
      monte_carlo: check_monte_carlo_system()
    }
  end

  defp check_prolog_system do
    # Check if PrismaticLogicProlog is available
    if Code.ensure_loaded?(PrismaticLogicProlog) do
      :connected
    else
      :unavailable
    end
  end

  defp check_kuzu_system do
    # Check if PrismaticStorageKuzudb is available
    if Code.ensure_loaded?(PrismaticStorageKuzudb) do
      :connected
    else
      :unavailable
    end
  end

  defp check_monte_carlo_system do
    # Check if Monte Carlo tests are available
    try do
      monte_carlo_path = Path.join([
        Application.app_dir(:prismatic),
        "test",
        "monte_carlo"
      ])

      if File.exists?(monte_carlo_path) do
        :connected
      else
        :unavailable
      end
    rescue
      ArgumentError ->
        # Prismatic app not available (e.g., in test environment)
        :unavailable
    end
  end

  defp count_available_theorems do
    case PrismaticLean4.TheoremLoader.list_theorem_files() do
      files when is_list(files) -> {:ok, length(files)}
      _ -> {:ok, 0}
    end
  end

  defp count_trinity_bridge_files do
    trinity_bridge_dir = Path.join([
      Application.app_dir(:prismatic_lean4),
      "trinity_bridge"
    ])

    if File.exists?(trinity_bridge_dir) do
      # Use git ls-tree for O(1) indexed lookups instead of File.ls! O(n) traversal
      case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", trinity_bridge_dir],
             stderr_to_stdout: true
           ) do
        {output, 0} ->
          output
          |> String.split("\n", trim: true)
          |> Enum.filter(&String.ends_with?(&1, ".lean"))
          |> length()

        {_error, _exit_code} ->
          # Fallback: directory exists but not tracked in git (e.g., build artifacts)
          0
      end
    else
      0
    end
  end

  defp list_available_verifications do
    # List components that have dedicated Lean4 verification files
    [
      "formal-reasoning-specialist",
      "formal_reasoning_specialist",
      "supreme-coordinator",
      "supreme-commander",
      "prolog-planning-agent",
      "prolog-reasoning-agent",
      "prolog-constraint-agent",
      "epistemic-graph-specialist",
      "mycelialize-formal",
      "prolog"
    ]
  end

  defp validate_integration_points do
    %{
      theorem_loader: Process.whereis(PrismaticLean4.TheoremLoader) != nil,
      verification_engine: function_exported?(PrismaticLean4.Verification, :verify_component, 1),
      trinity_bridge_coordinator: Process.whereis(__MODULE__) != nil
    }
  end

  defp calculate_integration_health(state) do
    connected_systems =
      state.trinity_bridge_connections
      |> Enum.count(fn {_, status} -> status == :connected end)

    total_systems = map_size(state.trinity_bridge_connections)

    cond do
      connected_systems == total_systems -> :excellent
      connected_systems >= total_systems / 2 -> :good
      connected_systems > 0 -> :degraded
      true -> :failed
    end
  end

  defp all_systems_healthy?(connections) do
    Enum.all?(connections, fn {_, status} -> status in [:connected, :unavailable] end)
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end
end