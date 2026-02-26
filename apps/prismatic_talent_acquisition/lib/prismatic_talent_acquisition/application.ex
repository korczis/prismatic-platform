defmodule PrismaticTalentAcquisition.Application do
  @moduledoc """
  Application module for PrismaticTalentAcquisition.

  Starts the OTP supervision tree with all necessary components for
  ethical talent acquisition intelligence.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Registry for talent acquisition processes
      {Registry, keys: :unique, name: PrismaticTalentAcquisition.Registry},

      # ETS-backed stores
      PrismaticTalentAcquisition.CandidateStore,
      PrismaticTalentAcquisition.IntelligenceStore,
      PrismaticTalentAcquisition.PipelineStore,

      # Core GenServers
      PrismaticTalentAcquisition.TalentIntelligence.Supervisor,
      PrismaticTalentAcquisition.CandidateDiscovery.Supervisor,
      PrismaticTalentAcquisition.AssessmentEngine.Supervisor,
      PrismaticTalentAcquisition.BiasMonitor.Supervisor,
      PrismaticTalentAcquisition.PipelineManager.Supervisor,

      # Background jobs
      PrismaticTalentAcquisition.Jobs.Supervisor,

      # Telemetry and monitoring
      PrismaticTalentAcquisition.Telemetry
    ]

    # Set up telemetry
    :telemetry.attach_many(
      "prismatic-talent-acquisition-telemetry",
      [
        [:prismatic_talent_acquisition, :candidate, :discovered],
        [:prismatic_talent_acquisition, :candidate, :assessed],
        [:prismatic_talent_acquisition, :bias, :detected],
        [:prismatic_talent_acquisition, :pipeline, :updated],
        [:prismatic_talent_acquisition, :intelligence, :refreshed]
      ],
      &PrismaticTalentAcquisition.Telemetry.handle_event/4,
      %{}
    )

    opts = [strategy: :one_for_one, name: PrismaticTalentAcquisition.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def stop(_state) do
    # Cleanup telemetry handlers
    :telemetry.detach("prismatic-talent-acquisition-telemetry")
    :ok
  end
end