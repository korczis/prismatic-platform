defmodule PrismaticWeb.LLM.CostTracker do
  @moduledoc """
  Tracks and calculates costs for LLM API usage.
  This is a stub implementation to prevent runtime errors.
  """

  @doc """
  Tracks usage and calculates costs for an LLM interaction.
  """
  def track_usage(turn_id, usage) do
    # Log the usage for now
    require Logger

    Logger.info("Cost tracking for turn #{turn_id}: #{inspect(usage)}")

    # Return a stub cost calculation
    {:ok,
     %{
       input_cost: 0.0,
       output_cost: 0.0,
       total_cost: 0.0,
       currency: "USD"
     }}
  end
end
