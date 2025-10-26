defmodule Prismatic.Trust.ContradictionEngine do
  @moduledoc """
  Multi-pass contradiction detection engine for epistemic consistency analysis.

  Detects four types of contradictions:
  1. **Temporal contradictions**: Timeline impossibilities (person can't be two places at once)
  2. **Logical contradictions**: Mutually exclusive statements ("I never met her" vs "We talked last week")
  3. **Semantic contradictions**: Value/commitment shifts without explanation
  4. **Behavioral contradictions**: Actions vs stated intentions

  Uses LLM-powered analysis with structured JSON output and citation tracking.
  """

  require Logger
  alias Prismatic.Catch.Evidence
  alias Prismatic.Trust.Prompts.ContradictionAnalyzer

  @type contradiction_type :: :temporal | :logical | :semantic | :behavioral
  @type severity :: :low | :medium | :high | :critical

  @type contradiction :: %{
          id: String.t(),
          type: contradiction_type(),
          statement_a: %{source_id: String.t(), excerpt: String.t()},
          statement_b: %{source_id: String.t(), excerpt: String.t()},
          explanation: String.t(),
          severity: severity(),
          citations: [%{source_id: String.t(), char_range: [integer()]}]
        }

  @type analysis_result :: %{
          summary: String.t(),
          consistency_score: float(),
          trust_shift_delta: float(),
          contradictions: [contradiction()],
          timeline_findings: [map()],
          uncertainties: [map()],
          recommendations: [map()],
          risk_flags: [String.t()],
          citations: [map()]
        }

  @doc """
  Analyzes evidence for contradictions and epistemic consistency.

  ## Parameters

    - case_id: UUID of the case
    - question: Optional specific question (defaults to general analysis)
    - opts: Options including:
      - :evidence_filter - Filter evidence by type or metadata
      - :model - LLM model to use (default: claude-3.5-sonnet)
      - :policy - Analysis policy (framing, tone, language)

  ## Returns

    - {:ok, analysis_result} - Analysis with contradictions and trust scores
    - {:error, reason} - Error details

  ## Example

      {:ok, result} = ContradictionEngine.analyze_evidence(
        "01234567-89ab-cdef-0123-456789abcdef",
        "Je tu rozpor v datech setkání?"
      )

      result.consistency_score
      # => 0.72

      result.contradictions
      # => [
      #   %{
      #     type: :temporal,
      #     statement_a: %{source_id: "msg-1", excerpt: "Sešli jsme se v pondělí"},
      #     statement_b: %{source_id: "msg-2", excerpt: "To setkání proběhlo v úterý"},
      #     severity: :low
      #   }
      # ]
  """
  @spec analyze_evidence(case_id :: String.t(), question :: String.t(), opts :: keyword()) ::
          {:ok, analysis_result()} | {:error, term()}
  def analyze_evidence(
        case_id,
        question \\ "Analyzuj konzistenci výpovědí v tomto případu.",
        opts \\ []
      ) do
    model = Keyword.get(opts, :model, "anthropic/claude-3.5-sonnet")
    policy = Keyword.get(opts, :policy, ContradictionAnalyzer.default_policy())

    with {:ok, evidence_list} <- fetch_case_evidence(case_id),
         {:ok, timeline} <- build_timeline(evidence_list),
         {:ok, artifacts} <- extract_artifacts(evidence_list),
         {:ok, prompt} <- build_analysis_prompt(question, timeline, artifacts, policy),
         {:ok, llm_response} <- call_llm(prompt, model),
         {:ok, parsed_response} <- parse_llm_response(llm_response),
         {:ok, validated_response} <- ContradictionAnalyzer.validate_response(parsed_response) do
      Logger.info(
        "Contradiction analysis complete for case #{case_id}: #{validated_response.contradictions |> length()} contradictions found"
      )

      {:ok, validated_response}
    else
      {:error, :no_evidence} ->
        Logger.warning("No evidence found for case #{case_id}")
        {:error, :no_evidence}

      {:error, reason} = error ->
        Logger.error("Contradiction analysis failed for case #{case_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Quick trust score calculation without full analysis.

  Useful for real-time trust gauge updates.

  ## Returns

    - {:ok, %{consistency_score: float, trust_shift_delta: float}} - Trust metrics
    - {:error, reason} - Error details
  """
  @spec quick_trust_score(case_id :: String.t(), opts :: keyword()) ::
          {:ok, %{consistency_score: float(), trust_shift_delta: float()}} | {:error, term()}
  def quick_trust_score(case_id, opts \\ []) do
    with {:ok, result} <- analyze_evidence(case_id, "Rychlé vyhodnocení důvěry.", opts) do
      {:ok,
       %{
         consistency_score: result.consistency_score,
         trust_shift_delta: result.trust_shift_delta
       }}
    end
  end

  # Private Functions

  defp fetch_case_evidence(case_id) do
    case Prismatic.Catch.list_evidence(case_id) do
      [] -> {:error, :no_evidence}
      evidence_list -> {:ok, evidence_list}
    end
  end

  defp build_timeline(evidence_list) do
    timeline =
      evidence_list
      |> Enum.map(&evidence_to_timeline_entry/1)
      |> Enum.sort_by(& &1.timestamp, DateTime)

    {:ok, timeline}
  end

  defp evidence_to_timeline_entry(%Evidence{} = evidence) do
    %{
      source_id: evidence.id,
      timestamp: evidence.inserted_at |> DateTime.to_iso8601(),
      text: evidence.extracted_text || get_text_from_metadata(evidence.meta),
      metadata: evidence.meta || %{}
    }
  end

  defp get_text_from_metadata(meta) when is_map(meta) do
    Map.get(meta, "content") || Map.get(meta, "text") || ""
  end

  defp get_text_from_metadata(_), do: ""

  defp extract_artifacts(evidence_list) do
    artifacts =
      evidence_list
      |> Enum.filter(&has_artifact?/1)
      |> Enum.map(&evidence_to_artifact/1)

    {:ok, artifacts}
  end

  defp has_artifact?(%Evidence{type: type}) when type in [:image, :file, :url], do: true
  defp has_artifact?(_), do: false

  defp evidence_to_artifact(%Evidence{} = evidence) do
    %{
      source_id: evidence.id,
      kind: Atom.to_string(evidence.type),
      text: evidence.extracted_text || "",
      metadata: evidence.meta || %{}
    }
  end

  defp build_analysis_prompt(question, timeline, artifacts, policy) do
    prompt = ContradictionAnalyzer.build_prompt(question, timeline, artifacts, policy)
    {:ok, prompt}
  end

  defp call_llm(prompt, model) do
    # Build messages array for LLM
    messages = [
      %{role: "system", content: prompt.system},
      %{role: "developer", content: prompt.developer},
      %{role: "user", content: prompt.user}
    ]

    # Using apply/3 to avoid compile-time dependency on PrismaticWeb
    try do
      case apply(PrismaticWeb.LLM.Orchestrator, :chat, [
             messages,
             [model: model, temperature: 0.3, max_tokens: 4000]
           ]) do
        {:ok, response} -> {:ok, response}
        {:error, reason} -> {:error, {:llm_error, reason}}
      end
    rescue
      UndefinedFunctionError ->
        Logger.error("PrismaticWeb.LLM.Orchestrator not available")
        {:error, :orchestrator_unavailable}
    end
  end

  defp parse_llm_response(response) when is_binary(response) do
    # Extract JSON from response (LLM might wrap it in markdown code blocks)
    json_str =
      response
      |> String.replace(~r/```json\n/, "")
      |> String.replace(~r/```\n?/, "")
      |> String.trim()

    case Jason.decode(json_str, keys: :atoms) do
      {:ok, parsed} -> {:ok, parsed}
      {:error, reason} -> {:error, {:json_parse_error, reason}}
    end
  end

  defp parse_llm_response(_), do: {:error, :invalid_llm_response}

  @doc """
  Detects temporal contradictions in timeline.

  Looks for:
  - Same person in multiple places at same time
  - Events with impossible chronology
  - Time-range overlaps
  """
  @spec detect_temporal_contradictions([map()]) :: {:ok, [contradiction()]} | {:error, term()}
  def detect_temporal_contradictions(timeline) do
    # TODO(CATCH-11): Implement timeline graph analysis
    # - Extract temporal claims from text using LLM
    # - Build timeline graph with KuzuDB
    # - Detect impossible overlaps
    # - Return structured contradictions

    Logger.info("Temporal contradiction detection: #{length(timeline)} timeline entries")
    {:ok, []}
  end

  @doc """
  Detects logical contradictions in statements.

  Looks for:
  - Mutually exclusive claims ("never" vs "sometimes")
  - Direct negations
  - Incompatible facts
  """
  @spec detect_logical_contradictions([map()]) :: {:ok, [contradiction()]} | {:error, term()}
  def detect_logical_contradictions(timeline) do
    # TODO(CATCH-12): Implement logical contradiction detection
    # - Use LLM to parse claims
    # - Build fact graph
    # - Detect mutual exclusivity
    # - Return structured contradictions

    Logger.info("Logical contradiction detection: #{length(timeline)} timeline entries")
    {:ok, []}
  end

  @doc """
  Detects semantic contradictions (value/commitment shifts).

  Looks for:
  - Changing commitments without explanation
  - Value shifts
  - Inconsistent preferences
  """
  @spec detect_semantic_contradictions([map()]) :: {:ok, [contradiction()]} | {:error, term()}
  def detect_semantic_contradictions(timeline) do
    # TODO(CATCH-13): Implement semantic contradiction detection
    # - Extract commitments/values from text
    # - Compare across timeline
    # - Detect unexplained shifts
    # - Return structured contradictions

    Logger.info("Semantic contradiction detection: #{length(timeline)} timeline entries")
    {:ok, []}
  end

  @doc """
  Detects behavioral contradictions (actions vs stated intentions).

  Looks for:
  - Actions contradicting stated plans
  - Behavior inconsistent with values
  - Broken commitments
  """
  @spec detect_behavioral_contradictions([map()]) :: {:ok, [contradiction()]} | {:error, term()}
  def detect_behavioral_contradictions(timeline) do
    # TODO(CATCH-14): Implement behavioral contradiction detection
    # - Extract stated intentions
    # - Extract actual behaviors
    # - Compare actions vs claims
    # - Return structured contradictions

    Logger.info("Behavioral contradiction detection: #{length(timeline)} timeline entries")
    {:ok, []}
  end
end
