defmodule PrismaticFlatzone.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children =
      [PrismaticFlatzone.Cache] ++
        auth_manager_child()

    opts = [strategy: :one_for_one, name: PrismaticFlatzone.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp auth_manager_child do
    if Application.get_env(:prismatic_flatzone, :start_auth_manager, true) do
      [PrismaticFlatzone.AuthManager]
    else
      []
    end
  end
end
