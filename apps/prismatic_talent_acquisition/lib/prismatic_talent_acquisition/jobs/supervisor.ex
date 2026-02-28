defmodule PrismaticTalentAcquisition.Jobs.Supervisor do
  @moduledoc """
  Supervisor for background job processes.

  Manages background jobs for talent acquisition including
  data refresh, intelligence gathering, and pipeline updates.
  """

  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      # Background job workers can be added here
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end