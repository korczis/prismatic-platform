defmodule PrismaticEmbodiment.IdentityInvariantEngine do
  @moduledoc """
  Per-avatar supervisor composing identity invariant guarantees.

  Starts three child GenServers:
  - PersonaDriftDetector: Page-Hinkley drift detection over tonal vectors
  - PersonaRollbackManager: Rollback decision logic on drift events
  - StabilityMonitor: Continuous stability scoring
  """

  use Supervisor

  require Logger

  @type avatar_id :: integer()
  @type via_tuple :: {:via, Registry, {atom(), avatar_id()}}

  @spec start_link(avatar_id()) :: Supervisor.on_start()
  def start_link(avatar_id) do
    Supervisor.start_link(__MODULE__, avatar_id, name: via_tuple(avatar_id))
  end

  @impl true
  def init(avatar_id) do
    Logger.debug("IdentityInvariantEngine.init for avatar_id=#{avatar_id}")

    children = [
      {PrismaticEmbodiment.IdentityInvariantEngine.PersonaDriftDetector, avatar_id},
      {PrismaticEmbodiment.IdentityInvariantEngine.PersonaRollbackManager, avatar_id},
      {PrismaticEmbodiment.IdentityInvariantEngine.StabilityMonitor, avatar_id}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  @spec whereis(avatar_id()) :: pid() | nil
  def whereis(avatar_id) do
    case Registry.lookup(PrismaticEmbodiment.Registry, avatar_id) do
      [{pid, _}] -> pid
      [] -> nil
    end
  end

  @spec via_tuple(avatar_id()) :: via_tuple()
  def via_tuple(avatar_id) do
    {:via, Registry, {PrismaticEmbodiment.Registry, avatar_id}}
  end

  @spec child_spec(avatar_id()) :: Supervisor.child_spec()
  def child_spec(avatar_id) do
    %{
      id: {__MODULE__, avatar_id},
      start: {__MODULE__, :start_link, [avatar_id]},
      restart: :transient,
      shutdown: 5000,
      type: :supervisor
    }
  end
end
