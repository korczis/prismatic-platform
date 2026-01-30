defmodule PrismaticInfluence.Application do
  @moduledoc """
  OTP Application for PrismaticInfluence.

  Manages the supervision tree for influence measurement and detection services.
  Note: This application is designed for DETECTION, not optimization.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Ethics enforcement must start first
      {PrismaticInfluence.Ethics.Server, []},

      # Core measurement services
      {PrismaticInfluence.Meter.Server, []},
      {PrismaticInfluence.DiscourseAnalyzer.Server, []},
      {PrismaticInfluence.Effectiveness.Server, []},
      {PrismaticInfluence.BehavioralTracker.Server, []},
      {PrismaticInfluence.ManipulationDetector.Server, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticInfluence.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
