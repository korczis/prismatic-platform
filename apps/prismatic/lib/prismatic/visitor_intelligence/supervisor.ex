defmodule Prismatic.VisitorIntelligence.Supervisor do
  @moduledoc """
  Supervisor for Visitor Intelligence processes.

  Manages the lifecycle of visitor intelligence related processes
  including session tracking, enrichment, and analytics.
  """

  use Supervisor

  @doc """
  Starts the Visitor Intelligence supervisor.
  """
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # IPInfo enrichment client for IP geolocation
      {Prismatic.VisitorIntelligence.Enrichment.IpinfoClient, []}

      # Additional enrichment providers can be added here
      # {Prismatic.VisitorIntelligence.Enrichment.ClearbitClient, []},
      # {Prismatic.VisitorIntelligence.Enrichment.HunterClient, []},
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
