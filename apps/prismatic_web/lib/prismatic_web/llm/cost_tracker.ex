defmodule PrismaticWeb.LLM.CostTracker do
  @moduledoc """
  Tracks and calculates costs for LLM API usage.
  This is a stub implementation to prevent runtime errors.
  """

  @doc """
  Tracks usage and calculates costs for an LLM interaction.
  """
  @spec track_usage(term(), term()) :: term()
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

  @doc """
  Gets cost summary metrics for the dashboard.
  """
  @spec get_summary() :: {:ok, term()} | {:error, term()}
  def get_summary do
    %{
      total_cost_today: 0.0,
      total_cost_month: 0.0,
      avg_cost_per_request: 0.0,
      requests_today: 0,
      currency: "USD"
    }
  end
end
