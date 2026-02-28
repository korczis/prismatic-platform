defmodule Prismatic.Formal.Supervisor do
  @moduledoc """
  Supervisor for Formal Verification subsystem.

  Manages the following processes:
  - ProofGenerator - Lean4 proof generation engine

  ## Supervision Tree

  ```
  Formal.Supervisor
  └── Formal.ProofGenerator (GenServer)
  ```
  """

  use Supervisor

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {Prismatic.Formal.ProofGenerator, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
