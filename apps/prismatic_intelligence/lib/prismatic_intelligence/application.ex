defmodule PrismaticIntelligence.Application do
  @moduledoc """
  OTP Application for the Prismatic Intelligence Engine.

  Supervision tree:

      PrismaticIntelligence.Supervisor (one_for_one)
      ├── Phoenix.PubSub (PrismaticIntelligence.PubSub)
      ├── AgentProfile.Registry (ETS-backed agent profiles)
      ├── Decision.Coordinator (decision orchestration)
      ├── Evaluation.Pipeline (outcome evaluation)
      └── Feedback.Loop (learning and adaptation)

  The order matters: PubSub must start first (event bus), then
  AgentProfile.Registry (ETS tables), then the pipeline components
  in data-flow order.
  """

  use Application

  @impl true
  @spec start(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start(_type, _args) do
    children = [
      {Phoenix.PubSub, name: PrismaticIntelligence.PubSub},
      PrismaticIntelligence.AgentProfile.Registry,
      PrismaticIntelligence.Decision.Coordinator,
      PrismaticIntelligence.Evaluation.Pipeline,
      PrismaticIntelligence.Feedback.Loop
    ]

    opts = [strategy: :one_for_one, name: PrismaticIntelligence.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
