defmodule Prismatic.CrossDomain.Supervisor do
  @moduledoc """
  Supervisor for cross-domain integration infrastructure.

  Manages the Registry for workflow process discovery and any future
  cross-domain coordination processes.

  ## Supervision Tree

  ```
  CrossDomain.Supervisor
  └── Registry (WorkflowRegistry) - Workflow process discovery
  ```

  ## Features

  - **Process Discovery**: Registry-based lookup for running workflows
  - **Fault Tolerance**: :one_for_one supervision strategy
  - **Dynamic Workflows**: Workflows spawn as needed under this supervisor

  ## Usage

  This supervisor is automatically started by Prismatic.Application.
  No manual interaction required.

  ## Registry

  The WorkflowRegistry enables process discovery for running workflows:

  ```elixir
  # Lookup workflow process
  case Registry.lookup(Prismatic.CrossDomain.WorkflowRegistry, workflow_id) do
    [{pid, _}] -> {:ok, pid}
    [] -> {:error, :not_found}
  end
  ```

  """

  use Supervisor
  require Logger

  @registry_name Prismatic.CrossDomain.WorkflowRegistry

  @doc """
  Starts the CrossDomain.Supervisor.

  Automatically started by Prismatic.Application supervision tree.

  ## Examples

      {:ok, pid} = CrossDomain.Supervisor.start_link([])

  """
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("CrossDomain.Supervisor starting")

    children = [
      # Registry for workflow process discovery
      {Registry, keys: :unique, name: @registry_name}
    ]

    # :one_for_one - If Registry crashes, restart only Registry
    # This is appropriate since workflows are independent processes
    Supervisor.init(children, strategy: :one_for_one)
  end
end
