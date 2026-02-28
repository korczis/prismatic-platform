defmodule Prismatic.Orchestration.UnifiedOrchestrator.CommandSelector do
  @moduledoc """
  Command structure selection based on mission complexity.

  Determines the appropriate hierarchical command structure:
  - Supreme Command (platform-wide missions)
  - Strategic Command (cross-domain planning)
  - Tactical Command (execution coordination)
  """

  require Logger

  @type command_structure :: %{
          supreme_command: String.t() | nil,
          strategic_command: String.t() | nil,
          tactical_command: String.t(),
          reasoning: String.t()
        }

  @doc """
  Select appropriate command structure for mission.

  ## Examples

      iex> CommandSelector.select(analysis)
      %{
        supreme_command: nil,
        strategic_command: "strategic-command",
        tactical_command: "tactical-command",
        reasoning: "Cross-domain coordination requires strategic planning"
      }
  """
  @spec select(map()) :: command_structure()
  def select(analysis) do
    structure = determine_structure(analysis)

    Logger.info("🎖️  Command Structure Selected:")
    Logger.info("   Supreme: #{structure.supreme_command || "None"}")
    Logger.info("   Strategic: #{structure.strategic_command || "None"}")
    Logger.info("   Tactical: #{structure.tactical_command}")
    Logger.info("   Reasoning: #{structure.reasoning}")

    structure
  end

  ## Private Functions

  defp determine_structure(analysis) do
    cond do
      requires_supreme_command?(analysis) ->
        %{
          supreme_command: "supreme-commander",
          strategic_command: "strategic-command",
          tactical_command: "tactical-command",
          reasoning: "Platform-wide impact and critical risk require supreme authority"
        }

      requires_strategic_command?(analysis) ->
        %{
          supreme_command: nil,
          strategic_command: "strategic-command",
          tactical_command: "tactical-command",
          reasoning: "Cross-domain coordination requires strategic planning"
        }

      true ->
        %{
          supreme_command: nil,
          strategic_command: nil,
          tactical_command: "tactical-command",
          reasoning: "Single-domain mission uses tactical coordination only"
        }
    end
  end

  defp requires_supreme_command?(analysis) do
    analysis.scope == :platform_wide or analysis.risk_level == :critical
  end

  defp requires_strategic_command?(analysis) do
    analysis.scope == :cross_domain or
      length(analysis.domains) >= 3 or
      analysis.risk_level == :high
  end
end
