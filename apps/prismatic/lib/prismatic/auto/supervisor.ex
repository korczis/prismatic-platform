defmodule Prismatic.Auto.Supervisor do
  @moduledoc """
  OTP Supervisor for the Auto GitLab development loop.

  Supervises the Coordinator GenServer which drives the autonomous
  pick -> analyze -> implement -> test -> commit -> sync cycle.

  ## Supervision Strategy

  Uses `:one_for_one` since the Coordinator is the only child.
  Restart strategy is `:transient` - only restarts on abnormal termination,
  allowing clean shutdowns without restart loops.
  """

  use Supervisor

  @doc """
  Starts the Auto supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    children = [
      {Prismatic.Auto.Coordinator, opts}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
