defmodule Prismatic.AIBridge.Provider.MockOpenAI do
  @moduledoc """
  Deterministic mock of the OpenAI Responses participant for the vertical slice
  and tests. Produces schema-valid handoff responses for `analyze`, `review`,
  `challenge`, and `verify` intents. No network, no secrets, fully deterministic.

  The production adapter replacing this mock must speak the OpenAI Responses API
  (`POST /v1/responses`) behind the same `Prismatic.AIBridge.Provider` contract;
  see `docs/development/ai-collaboration-provider-adapters.md`.
  """

  @behaviour Prismatic.AIBridge.Provider

  @impl true
  def provider_name, do: :openai_responses

  @impl true
  def capabilities, do: [:analyze, :review, :challenge, :verify, :summarize]

  @impl true
  def health(_opts), do: {:ok, %{status: :ok, provider: provider_name(), mock: true}}

  @impl true
  def execute(%{"intent" => intent} = request, _opts) do
    {:ok, response_for(intent, request)}
  end

  def execute(_request, _opts), do: {:error, :missing_intent}

  defp response_for("analyze", request) do
    base(request, "Analysis complete: scope understood, plan proposed.")
    |> Map.put("findings", [
      %{"kind" => "plan", "detail" => "Implement the requested vertical slice."}
    ])
    |> Map.put("claims", [
      %{"statement" => "Architecture is feasible", "confidence" => 0.8}
    ])
  end

  defp response_for("review", request) do
    base(request, "Review complete: one blocking finding identified.")
    |> Map.put("findings", [
      %{"kind" => "bug", "severity" => "blocking", "detail" => "Missing nil guard on input."}
    ])
  end

  defp response_for("challenge", request) do
    base(request, "Challenge complete: claim not yet substantiated by evidence.")
    |> Map.put("findings", [
      %{"kind" => "challenge", "detail" => "Claim lacks a reproducing test artifact."}
    ])
  end

  defp response_for("verify", request) do
    base(request, "Verification complete: evidence corroborates the claim.")
  end

  defp response_for(_other, request) do
    base(request, "Acknowledged.")
  end

  defp base(request, summary) do
    %{
      "schema_version" => "1.0.0",
      "handoff_id" => Map.get(request, "handoff_id"),
      "mission_id" => Map.get(request, "mission_id"),
      "status" => "completed",
      "summary" => summary,
      "artifacts" => [],
      "usage" => %{"input_tokens" => 800, "output_tokens" => 400, "cost" => 0.02}
    }
  end
end
