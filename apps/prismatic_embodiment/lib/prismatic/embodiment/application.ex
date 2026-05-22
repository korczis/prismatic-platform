defmodule PrismaticEmbodiment.Application do
  @moduledoc false
  use Application

  @impl true
  @spec start(Application.start_type(), term()) ::
          {:ok, pid()} | {:ok, pid(), term()} | {:error, term()}
  def start(_type, _args) do
    init_ets_tables()

    children = [
      {Registry, keys: :unique, name: PrismaticEmbodiment.Registry},
      {Phoenix.PubSub, name: PrismaticEmbodiment.PubSub}
    ]

    opts = [strategy: :one_for_one, name: PrismaticEmbodiment.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @spec init_ets_tables() :: :ok
  defp init_ets_tables do
    tables = [
      {:prismatic_embodiment_persona_cache, :set},
      {:prismatic_embodiment_identity_cache, :set},
      {:prismatic_embodiment_drift_window, :bag}
    ]

    for {table, type} <- tables do
      try do
        :ets.new(table, [type, :public, :named_table])
      rescue
        ArgumentError -> :ok
      end
    end

    :ok
  end
end
