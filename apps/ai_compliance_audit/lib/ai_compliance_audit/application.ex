defmodule AiComplianceAudit.Application do
  @moduledoc """
  AI Compliance Audit Application leveraging sophisticated Prismatic Platform capabilities.

  This OTP application provides enterprise-grade AI compliance auditing services
  for the 5,000 EUR audit product, utilizing advanced mathematical and statistical
  capabilities from prismatic_core and prismatic_algorithms.

  ## Architecture

  - **Orchestrator**: AiComplianceAudit.AuditOrchestrator for comprehensive audit coordination
  - **Signal Processing**: Leverages PrismaticCore.Mycelial.SignalRouter
  - **Mathematical Analysis**: Uses PrismaticAlgorithms for calibration, drift, uncertainty
  - **Risk Assessment**: PrismaticCore.MonteCarlo for probabilistic modeling
  - **Validation Workflows**: PrismaticCore.Schema.ValidationChain with L8 consciousness
  - **Stability Analysis**: PrismaticCore.Bifurcation for mathematical rigor
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # AI Compliance Audit supervision tree
      {Registry, keys: :unique, name: AiComplianceAudit.Registry},

      # Enterprise audit orchestration supervisor
      {DynamicSupervisor, strategy: :one_for_one, name: AiComplianceAudit.DynamicSupervisor}
    ]

    opts = [strategy: :one_for_one, name: AiComplianceAudit.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
