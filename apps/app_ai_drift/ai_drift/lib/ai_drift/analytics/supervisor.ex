defmodule AppAiDrift.Analytics.Supervisor do
  @moduledoc """
  Supervisor for the Analytics subsystem including the Epistemic Engine.

  Manages:
  - EpistemicEngine: State machine for epistemic confidence tracking
  - Integration services for coordinating with other subsystems

  This supervisor ensures proper startup order and restart strategies
  for the analytics components.
  """

  use Supervisor

  @doc """
  Starts the Analytics supervisor.
  """
  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      # Epistemic Engine - core state machine
      {AppAiDrift.Analytics.EpistemicEngine,
       [
         name: AppAiDrift.Analytics.EpistemicEngine,
         persistence_window: 3,
         initial_state: :unknown
       ]},

      # ETS table for fast metric lookups (optional)
      %{
        id: :analytics_metrics_table,
        start: {__MODULE__, :init_ets_table, []},
        type: :worker
      }
    ]

    # Supervise with one-for-one strategy
    # If one child fails, only restart that child
    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc false
  def init_ets_table do
    # Use unique table name to avoid collision with PrismaticStorage.Analytics
    table_name = :ai_drift_analytics_metrics

    # Check if table already exists
    case :ets.whereis(table_name) do
      :undefined ->
        _table =
          :ets.new(table_name, [
            :named_table,
            :public,
            :set,
            read_concurrency: true,
            write_concurrency: true
          ])

        # Return :ignore to satisfy supervisor - ETS tables don't have pids
        :ignore

      _tid ->
        # Table already exists
        :ignore
    end
  end
end
