defmodule Prismatic.Social.Loaders.LoadersSupervisor do
  @moduledoc """
  Supervisor for traits and modalities loaders.

  Manages both `TraitsLoader` and `ModalitiesLoader` GenServers with `:one_for_one` strategy,
  ensuring independent failure isolation and automatic restarts.

  ## Supervision Tree

      LoadersSupervisor (one_for_one)
      ├── TraitsLoader - Loads 270 traits from registry
      └── ModalitiesLoader - Loads 200 modalities from registry

  ## Restart Strategy

  - **Strategy**: `:one_for_one` - If one loader crashes, only that loader restarts
  - **Max restarts**: 3 failures per 5 seconds before supervisor terminates
  - **Restart type**: `:permanent` - Loaders always restart on failure

  ## Telemetry

  Both loaders emit telemetry events during startup:
  - `[:prismatic, :traits_loader, :start|:stop|:exception]`
  - `[:prismatic, :modalities_loader, :start|:stop|:exception]`

  ## Example

      # Start via application supervision tree
      children = [
        Prismatic.Social.Loaders.LoadersSupervisor
      ]

      Supervisor.start_link(children, strategy: :one_for_one)

  """
  use Supervisor

  alias Prismatic.Social.Loaders.{ModalitiesLoader, TraitsLoader}

  @doc """
  Starts the loaders supervisor.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {TraitsLoader, [name: TraitsLoader]},
      {ModalitiesLoader, [name: ModalitiesLoader]}
    ]

    # :one_for_one - Independent failure isolation
    # If TraitsLoader crashes, ModalitiesLoader continues running
    Supervisor.init(children, strategy: :one_for_one, max_restarts: 3, max_seconds: 5)
  end
end
