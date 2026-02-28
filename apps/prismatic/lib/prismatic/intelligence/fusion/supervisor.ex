defmodule Prismatic.Intelligence.Fusion.Supervisor do
  @moduledoc """
  Supervisor for Intelligence Fusion subsystem.

  Manages the following processes:
  - FusionEngine - Real-time intelligence fusion with Broadway integration
  - CEPProcessor - Complex Event Processing engine

  ## Supervision Tree

  ```
  Fusion.Supervisor
  ├── Fusion.Engine (GenServer)
  └── Fusion.CEPProcessor (GenServer)
  ```
  """

  use Supervisor

  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {Prismatic.Intelligence.Fusion.Engine, []},
      {Prismatic.Intelligence.Fusion.CEPProcessor, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
