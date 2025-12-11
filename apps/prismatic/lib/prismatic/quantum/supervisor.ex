defmodule Prismatic.Quantum.Supervisor do
  @moduledoc """
  Supervisor for Quantum-Inspired Optimization subsystem.

  Manages the following processes:
  - Optimizer - Quantum-inspired optimization engine

  ## Supervision Tree

  ```
  Quantum.Supervisor
  └── Quantum.Optimizer (GenServer)
  ```
  """

  use Supervisor

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {Prismatic.Quantum.Optimizer, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
