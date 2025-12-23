defmodule PrismaticVisitorIntelligence.Scoring.EngagementScorer do
  @moduledoc """
  Engagement scoring for visitor sessions.
  Stub implementation - full scoring logic to be implemented in Phase 3.
  """

  @spec calculate(map()) :: map()
  def calculate(_session_data) do
    %{total: 0.0, components: %{}, confidence: 0.0}
  end
end
