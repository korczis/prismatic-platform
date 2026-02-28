defmodule PrismaticTranscendenceEngine.EvolutionStrategies do
  @moduledoc """
  Evolution Strategy Registry

  Defines available evolution strategies for the transcendence engine.
  """

  @doc """
  Get all available evolution strategies.
  """
  @spec available_strategies() :: list()
  def available_strategies do
    [
      %{
        type: :performance_degradation,
        name: "Performance Recovery Strategy",
        description: "Addresses performance degradation issues",
        parameters: %{priority: :high, duration: 60_000}
      },
      %{
        type: :capability_enhancement,
        name: "Capability Enhancement Strategy",
        description: "Enhances system capabilities",
        parameters: %{priority: :medium, duration: 90_000}
      },
      %{
        type: :architecture_optimization,
        name: "Architecture Optimization Strategy",
        description: "Optimizes system architecture",
        parameters: %{priority: :medium, duration: 120_000}
      },
      %{
        type: :maintenance,
        name: "Maintenance Strategy",
        description: "Regular system maintenance",
        parameters: %{priority: :low, duration: 30_000}
      },
      %{
        type: :general_optimization,
        name: "General Optimization Strategy",
        description: "General system optimization",
        parameters: %{priority: :medium, duration: 60_000}
      }
    ]
  end
end