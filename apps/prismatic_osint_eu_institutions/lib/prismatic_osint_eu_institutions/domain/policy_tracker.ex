defmodule PrismaticOsintEuInstitutions.Domain.PolicyTracker do
  @moduledoc """
  Track EU policy proposals through the legislative process.

  Monitors policy lifecycle from Commission proposal through Parliament votes
  to final adoption and implementation.
  """

  alias PrismaticOsintEuInstitutions.Adapters.EU.{Commission, EurLex}

  @doc "Track policy proposal through all stages"
  @spec track_proposal(String.t()) :: {:ok, map()} | {:error, term()}
  def track_proposal(celex_or_com_number) do
    with {:ok, proposal} <- Commission.get_policy_status(celex_or_com_number),
         {:ok, legal_act} <- EurLex.get_by_celex(celex_or_com_number),
         {:ok, timeline} <- build_timeline(proposal, legal_act) do
      {:ok,
       %{
         identifier: celex_or_com_number,
         current_stage: determine_stage(proposal, legal_act),
         timeline: timeline,
         next_steps: predict_next_steps(proposal),
         estimated_adoption: estimate_adoption_date(timeline)
       }}
    end
  end

  @doc "Get all active proposals for a topic"
  @spec get_active_proposals(String.t()) :: {:ok, [map()]} | {:error, term()}
  def get_active_proposals(topic) do
    Commission.search(topic, doc_type: :policy_proposal)
  end

  defp build_timeline(proposal, _legal_act) do
    {:ok,
     [
       %{stage: :proposal, date: proposal.published_date, actor: "Commission"},
       %{stage: :parliament_reading, date: nil, actor: "Parliament"},
       %{stage: :council_position, date: nil, actor: "Council"}
     ]}
  end

  defp determine_stage(proposal, _legal_act) do
    Map.get(proposal, :status, :proposed)
  end

  defp predict_next_steps(_proposal), do: ["Parliamentary reading", "Council position"]

  defp estimate_adoption_date(timeline) do
    case List.last(timeline) do
      %{date: date} when not is_nil(date) -> Date.add(date, 365)
      _ -> nil
    end
  end
end
