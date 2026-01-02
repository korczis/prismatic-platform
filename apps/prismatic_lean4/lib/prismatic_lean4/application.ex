defmodule PrismaticLean4.Application do
  @moduledoc """
  Application module for PrismaticLean4.

  Starts the Lean4 formal verification system and initializes Trinity Bridge integration.
  """

  use Application
  require Logger

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

iex> PrismaticLean4.Application.start(arg_1, arg_1)
    result

iex> PrismaticLean4.Application.start(arg_2, arg_2)
    result

iex> PrismaticLean4.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    Logger.info("[PrismaticLean4] Starting Lean4 formal verification system...")

    children = [
      # Theorem loader GenServer for caching loaded theorems
      {PrismaticLean4.TheoremLoader, []},

      # Trinity Bridge integration supervisor
      {PrismaticLean4.TrinityBridge, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticLean4.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[PrismaticLean4] Started successfully")
        {:ok, pid}

      {:error, reason} ->
        Logger.error("[PrismaticLean4] Failed to start: #{inspect(reason)}")
        {:error, reason}
    end
  end
end