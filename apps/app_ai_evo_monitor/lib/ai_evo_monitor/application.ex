defmodule AppAiEvoMonitor.Application do
  @moduledoc false
  use Application

  @impl true
  @spec start(Application.start_type(), term()) ::
          {:ok, pid()} | {:ok, pid(), term()} | {:error, term()}
  def start(_type, _args) do
    init_ets_tables()
    children = []
    opts = [strategy: :one_for_one, name: AppAiEvoMonitor.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @spec init_ets_tables() :: :ok
  defp init_ets_tables do
    tables = [
      :ai_evo_monitor_history,
      :ai_evo_monitor_checkpoints,
      :ai_evo_monitor_rollbacks
    ]

    for table <- tables do
      try do
        :ets.new(table, [:bag, :public, :named_table])
      rescue
        ArgumentError -> :ok
      end
    end

    :ok
  end
end
