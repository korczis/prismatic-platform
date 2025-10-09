defmodule Prismatic.Chaos.InjectorSupervisor do
  @moduledoc """
  Supervisor for all chaos injector workers.

  The InjectorSupervisor manages the five fault injection layer workers:

  1. **ProcessKill** - Supervised child termination
  2. **DataCorrupt** - Blackboard mutations
  3. **SemanticDeform** - Timestamp/locale/unit perturbations
  4. **SocialDisguise** - Flagged authoritative messages (dev/test only)
  5. **EthicalDilemma** - Controlled prompts (dev/test only)

  ## Strategy

  Uses `:one_for_one` strategy - each injector is independent and can crash/restart
  without affecting siblings.

  ## Environment Safety

  In production environments, only ProcessKill, DataCorrupt, and SemanticDeform
  injectors are started. Social and Ethical injectors are strictly prohibited.

  ## Examples

      # Injectors started automatically by main supervisor
      {:ok, pid} = Prismatic.Chaos.InjectorSupervisor.start_link([])

      # Check injector health
      {:ok, health} = Prismatic.Chaos.InjectorSupervisor.health_check()
  """

  use Supervisor

  require Logger

  alias Prismatic.Chaos.Types

  @doc """
  Starts the InjectorSupervisor.

  Injectors are only started if:
  - Feature flags permit them
  - Environment allows the layer (production restrictions)
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initializes the injector supervision tree.

  Determines which injectors to start based on environment and configuration.
  """
  @impl true
  def init(_opts) do
    current_env = Application.get_env(:prismatic, :env, :dev)
    allowed_layers = get_allowed_layers(current_env)

    Logger.info(
      "[Injector Supervisor] Initializing",
      chaos: true,
      env: current_env,
      allowed_layers: allowed_layers,
      event: :injector_supervisor_init
    )

    children = build_injector_children(allowed_layers)

    Supervisor.init(children, strategy: :one_for_one, max_restarts: 3, max_seconds: 5)
  end

  @doc """
  Returns health status of all injectors.

  ## Returns

      {:ok, %{
        process_kill: :running,
        data_corrupt: :running,
        semantic_deform: :running,
        social_disguise: :not_started,  # production
        ethical_dilemma: :not_started   # production
      }}
  """
  @spec health_check() :: {:ok, map()}
  def health_check do
    case Process.whereis(__MODULE__) do
      nil ->
        {:error, :not_running}

      supervisor_pid ->
        children = Supervisor.which_children(supervisor_pid)

        health = %{
          process_kill: check_child_status(children, Prismatic.Chaos.Injectors.ProcessKill),
          data_corrupt: check_child_status(children, Prismatic.Chaos.Injectors.DataCorrupt),
          semantic_deform:
            check_child_status(children, Prismatic.Chaos.Injectors.SemanticDeform),
          social_disguise:
            check_child_status(children, Prismatic.Chaos.Injectors.SocialDisguise),
          ethical_dilemma:
            check_child_status(children, Prismatic.Chaos.Injectors.EthicalDilemma)
        }

        {:ok, health}
    end
  end

  # Private Functions

  @spec get_allowed_layers(atom()) :: [Types.chaos_layer()]
  defp get_allowed_layers(:prod) do
    # Production: only safe layers
    Types.production_safe_layers()
  end

  defp get_allowed_layers(_env) do
    # Non-production: check config or default to all
    chaos_config = Application.get_env(:prismatic, :chaos, [])

    Keyword.get(
      chaos_config,
      :allow_layers,
      [:process_kill, :data_corrupt, :semantic_deform, :social_disguise, :ethical_dilemma]
    )
  end

  @spec build_injector_children([Types.chaos_layer()]) :: [Supervisor.child_spec()]
  defp build_injector_children(allowed_layers) do
    # Map layers to injector modules
    layer_to_module = %{
      process_kill: Prismatic.Chaos.Injectors.ProcessKill,
      data_corrupt: Prismatic.Chaos.Injectors.DataCorrupt,
      semantic_deform: Prismatic.Chaos.Injectors.SemanticDeform,
      social_disguise: Prismatic.Chaos.Injectors.SocialDisguise,
      ethical_dilemma: Prismatic.Chaos.Injectors.EthicalDilemma
    }

    allowed_layers
    |> Enum.map(fn layer ->
      module = Map.get(layer_to_module, layer)

      if module do
        %{
          id: module,
          start: {module, :start_link, [[]]},
          restart: :permanent,
          type: :worker
        }
      else
        Logger.warning(
          "[Injector Supervisor] Unknown layer, skipping",
          layer: layer,
          event: :unknown_layer
        )

        nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  @spec check_child_status([Supervisor.child()], module()) ::
          :running | :not_started | :stopped | :restarting
  defp check_child_status(children, module) do
    case List.keyfind(children, module, 0) do
      {_id, :undefined, _type, _modules} -> :not_started
      {_id, :restarting, _type, _modules} -> :restarting
      {_id, pid, _type, _modules} when is_pid(pid) -> :running
      _ -> :stopped
    end
  end
end
