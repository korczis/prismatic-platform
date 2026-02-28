defmodule PrismaticNarrative.Application do
  @moduledoc """
  OTP Application for Prismatic Narrative Layer.

  Provides supervision tree and application lifecycle management
  for the narrative execution system.

  ## Architecture

  The application starts minimal infrastructure by design - the Narrative
  Layer is intentionally stateless to prevent identity persistence.

  ### Supervision Tree

  ```
  PrismaticNarrative.Supervisor
  ├── PrismaticNarrative.Registry       # Process registry
  ├── PrismaticNarrative.TaskSupervisor # Async composition tasks
  └── PrismaticNarrative.ProjectionPool # Projection workers
  ```

  ## Safety Design

  The supervision tree deliberately excludes:
  - Persistent state storage
  - Long-running narrative servers
  - Identity caching mechanisms

  This ensures narratives are ephemeral compositions rather than
  persistent entities.
  """

  use Application

  @impl true
  @spec start(atom(), list()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    children = [
      # Registry for narrative composition processes
      {Registry, keys: :unique, name: PrismaticNarrative.Registry},

      # Task supervisor for async composition operations
      {Task.Supervisor, name: PrismaticNarrative.TaskSupervisor},

      # Dynamic supervisor for projection workers (stateless, short-lived)
      {DynamicSupervisor,
       name: PrismaticNarrative.ProjectionSupervisor,
       strategy: :one_for_one,
       max_children: 100}
    ]

    # Conditionally add telemetry if configured
    children =
      if telemetry_enabled?() do
        children ++ [PrismaticNarrative.Telemetry]
      else
        children
      end

    opts = [strategy: :one_for_one, name: PrismaticNarrative.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  @spec stop(term()) :: :ok
  def stop(_state) do
    # No persistent state to clean up - by design
    :ok
  end

  @doc """
  Check if the narrative system is running.

  ## Examples

      iex> PrismaticNarrative.Application.running?()
      true

  """
  @spec running?() :: boolean()
  def running? do
    case Process.whereis(PrismaticNarrative.Supervisor) do
      nil -> false
      pid -> Process.alive?(pid)
    end
  end

  # Private helpers

  defp telemetry_enabled? do
    Application.get_env(:prismatic_narrative, :telemetry_enabled, true)
  end
end
