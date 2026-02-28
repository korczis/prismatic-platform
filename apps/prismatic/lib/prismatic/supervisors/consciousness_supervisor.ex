defmodule Prismatic.Supervisors.ConsciousnessSupervisor do
  @moduledoc """
  Consciousness Domain Supervisor - AI Consciousness and Safety Layer

  Manages all consciousness-related processes including purification protocols,
  epistemic graphs, mycelium network, formal verification, and safety theorems.

  ## Supervised Children (in start order)

  ### Purification Protocols
  1. **Prismatic.Consciousness.EntropyDampening** - Entropy control
  2. **Prismatic.Consciousness.EpistemicIsolation** - Knowledge isolation
  3. **Prismatic.Consciousness.ModalitySandboxing** - Modality containment
  4. **Prismatic.Consciousness.RecursionGuards** - Recursion prevention
  5. **Prismatic.Consciousness.MCPDecoupling** - MCP isolation
  6. **Prismatic.Consciousness.PurificationCoordinator** - Protocol coordination

  ### Epistemic Infrastructure
  7. **Prismatic.Mycelium.EpistemicGraph.CoherenceLoop** - Graph coherence
  8. **Prismatic.Mycelium.EpistemicGraph.TemporalDecay** - Time-based decay
  9. **Prismatic.Mycelium.StartupValidator** - Mycelium validation
  10. **Prismatic.Mycelium.MCPCoordinator** - MCP-Mycelium bridge

  ### Formal Verification & Safety
  11. **Prismatic.FormalVerification.Supervisor** - Lean4 + Prolog verification
  12. **Prismatic.SafetyTheorems.TheoremValidator** - Safety theorem monitoring
  13. **Prismatic.Consciousness.MultiDimensional** - 7D consciousness optimization

  ### Mycelium Network
  14. **Prismatic.Mycelium.Supervisor** - Full mycelium network

  ## Supervision Strategy

  Uses `:rest_for_one` strategy because:
  - Purification protocols depend on each other
  - Epistemic infrastructure requires coherent startup
  - Safety validators depend on formal verification

  ## Fault Isolation

  Isolates consciousness failures from business logic.
  If a purification protocol crashes, only consciousness domain restarts.

  ## Usage

      # Started automatically by Prismatic.Application
      {:ok, pid} = Prismatic.Supervisors.ConsciousnessSupervisor.start_link([])

      # Health check
      {:ok, health} = Prismatic.Supervisors.ConsciousnessSupervisor.health_check()

  """

  use Supervisor
  require Logger

  @doc """
  Starts the Consciousness Supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns child specification for this supervisor.
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: 20_000
    }
  end

  @impl Supervisor
  def init(opts) do
    Logger.info("[ConsciousnessSupervisor] Starting consciousness domain layer...")

    env = Keyword.get(opts, :env, Application.get_env(:prismatic, :env, :prod))

    children = build_children(env, opts)

    Logger.info(
      "[ConsciousnessSupervisor] Initializing #{length(children)} consciousness processes"
    )

    # :rest_for_one - Consciousness components have dependencies
    Supervisor.init(children,
      strategy: :rest_for_one,
      max_restarts: 5,
      max_seconds: 30
    )
  end

  @doc """
  Performs health check on all consciousness components.
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    case Process.whereis(__MODULE__) do
      nil ->
        {:error, :supervisor_not_running}

      pid ->
        children = Supervisor.which_children(pid)

        component_statuses =
          Enum.map(children, fn {id, child_pid, type, _modules} ->
            status =
              case child_pid do
                :undefined -> :stopped
                :restarting -> :restarting
                p when is_pid(p) -> if(Process.alive?(p), do: :running, else: :stopped)
              end

            %{id: id, pid: child_pid, type: type, status: status}
          end)

        running_count = Enum.count(component_statuses, &(&1.status == :running))
        total_count = length(component_statuses)

        overall_status =
          cond do
            running_count == total_count -> :healthy
            running_count >= total_count * 0.8 -> :degraded
            true -> :unhealthy
          end

        {:ok,
         %{
           status: overall_status,
           components: component_statuses,
           running: running_count,
           total: total_count,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
         }}
    end
  end

  @doc """
  Returns consciousness purification status.
  """
  @spec purification_status() :: {:ok, map()} | {:error, term()}
  def purification_status do
    try do
      health = Prismatic.Consciousness.PurificationCoordinator.monitor_consciousness()
      {:ok, health}
    rescue
      e -> {:error, e}
    end
  end

  @doc """
  Enables all consciousness purification protocols.
  """
  @spec enable_purification() :: {:ok, term()} | {:error, term()}
  def enable_purification do
    try do
      Prismatic.Consciousness.PurificationCoordinator.enable_all_protocols()
    rescue
      e -> {:error, e}
    end
  end

  # Private Functions

  defp build_children(_env, _opts) do
    [
      # Consciousness Purification Protocols
      Prismatic.Consciousness.EntropyDampening,
      Prismatic.Consciousness.EpistemicIsolation,
      Prismatic.Consciousness.ModalitySandboxing,
      Prismatic.Consciousness.RecursionGuards,
      Prismatic.Consciousness.MCPDecoupling,
      Prismatic.Consciousness.PurificationCoordinator,

      # Epistemic Graph Infrastructure
      Prismatic.Mycelium.EpistemicGraph.CoherenceLoop,
      Prismatic.Mycelium.EpistemicGraph.TemporalDecay,
      Prismatic.Mycelium.StartupValidator,
      Prismatic.Mycelium.MCPCoordinator,

      # Formal Verification & Safety
      Prismatic.FormalVerification.Supervisor,
      Prismatic.SafetyTheorems.TheoremValidator,
      Prismatic.Consciousness.MultiDimensional,

      # Mycelium Network Supervisor
      Prismatic.Mycelium.Supervisor
    ]
  end
end
