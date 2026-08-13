defmodule Prismatic.Simulation.Lifecycle do
  @moduledoc """
  Generic simulation lifecycle: status transitions and their kernel-reserved
  event types.

  Lifecycle transitions are **event-driven** — they are applied through the same
  event stream as domain events, so replay reproduces status exactly. The
  reserved event types are handled by `Prismatic.Simulation.Reducer` itself
  rather than delegated to the scenario.

  Allowed transitions:

      initialized → running | failed
      running     → paused | completed | failed
      paused      → running | failed

  Terminal states (`completed`, `failed`) accept no further transitions.
  """

  @type status :: :initialized | :running | :paused | :completed | :failed

  @reserved_event_types %{
    started: :simulation_started,
    paused: :simulation_paused,
    resumed: :simulation_resumed,
    completed: :simulation_completed,
    failed: :simulation_failed,
    initialized: :simulation_initialized
  }

  @transitions %{
    initialized: [:running, :failed],
    running: [:paused, :completed, :failed],
    paused: [:running, :failed],
    completed: [],
    failed: []
  }

  @event_to_status %{
    simulation_initialized: :initialized,
    simulation_started: :running,
    simulation_paused: :paused,
    simulation_resumed: :running,
    simulation_completed: :completed,
    simulation_failed: :failed
  }

  @doc "Whether an event type is a kernel-reserved lifecycle event."
  @spec reserved_event_type?(atom() | String.t()) :: boolean()
  def reserved_event_type?(type), do: Map.has_key?(@event_to_status, type)

  @doc "The set of kernel-reserved lifecycle event types."
  @spec reserved_event_types() :: [atom()]
  def reserved_event_types, do: Map.keys(@event_to_status)

  @doc "The target status a reserved lifecycle event moves the simulation into."
  @spec status_for_event(atom()) :: status() | nil
  def status_for_event(type), do: Map.get(@event_to_status, type)

  @doc "The reserved event type corresponding to a lifecycle action."
  @spec event_type_for(atom()) :: atom() | nil
  def event_type_for(action), do: Map.get(@reserved_event_types, action)

  @doc """
  Whether a status transition is permitted.

  ## Examples

      iex> Prismatic.Simulation.Lifecycle.allowed?(:running, :paused)
      true
      iex> Prismatic.Simulation.Lifecycle.allowed?(:completed, :running)
      false
  """
  @spec allowed?(status(), status()) :: boolean()
  def allowed?(from, to) do
    to in Map.get(@transitions, from, [])
  end
end
