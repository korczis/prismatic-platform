defmodule Prismatic.FormalVerification.Supervisor do
  @moduledoc """
  Supervisor for the Formal Verification subsystem.

  Manages:
  - FormalVerification.Engine - Core verification engine
  - Auto-loading and self-evolution of verification rules

  ## Supervision Strategy

  Uses :one_for_one strategy - each child is independent.
  If the Engine crashes, it restarts with fresh state and reloads proofs/rules.
  """

  use Supervisor

  @doc """
  Starts the Formal Verification Supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl Supervisor
  def init(_opts) do
    children = [
      {Prismatic.FormalVerification.Engine, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
