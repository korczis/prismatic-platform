defmodule PrismaticAiAlignmentCore.Application do
  @moduledoc false

  use Application

  @impl true
  @spec start(Application.start_type(), term()) ::
          {:ok, pid()} | {:ok, pid(), term()} | {:error, term()}
  def start(_type, _args) do
    children = []

    opts = [strategy: :one_for_one, name: PrismaticAiAlignmentCore.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
