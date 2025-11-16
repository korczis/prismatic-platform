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
  @spec quick_trust_score(term(), term()) :: term()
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
  def detect_temporal_contradictions([]) do
    Logger.info("Temporal contradiction detection: empty timeline")
    {:ok, []}
  end

  @spec detect_temporal_contradictions(term()) :: term()
  def detect_temporal_contradictions(timeline) do
    Logger.info("Temporal contradiction detection: #{length(timeline)} timeline entries")

    # Build prompt for temporal analysis
    timeline_text =
      timeline
      |> Enum.with_index(1)
      |> Enum.map_join("\n", fn {entry, idx} ->
        """
        [#{idx}] #{entry.timestamp}
        Source: #{entry.source_id}
        Text: #{String.slice(entry.text || "", 0, 500)}
        """
      end)

    prompt = """
    Analyze the following timeline for temporal contradictions.

    Timeline entries:
    #{timeline_text}

    Detect contradictions where:
    - Same person/entity appears in multiple places at same time
    - Events have impossible chronology (effect before cause)
    - Time ranges overlap impossibly

    Return a JSON array of contradictions in this format:
    [
      {
        "id": "temp-contradiction-1",
        "type": "temporal",
        "statement_a": {"source_id": "entry-1", "excerpt": "excerpt from first entry"},
        "statement_b": {"source_id": "entry-2", "excerpt": "excerpt from second entry"},
        "explanation": "Detailed explanation of the temporal impossibility",
        "severity": "high",
        "citations": [{"source_id": "entry-1", "char_range": [0, 100]}]
      }
    ]

    If no contradictions found, return empty array: []
    """

    case call_llm_for_detection(prompt, "anthropic/claude-3.5-sonnet") do
      {:ok, contradictions} when is_list(contradictions) ->
        Logger.info("Found #{length(contradictions)} temporal contradictions")
        {:ok, contradictions}

      {:ok, _} ->
        Logger.warning("LLM returned non-list response for temporal detection")
        {:ok, []}

      {:error, reason} ->
        Logger.error("Temporal contradiction detection failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Detects logical contradictions in statements.

  Looks for:
  - Mutually exclusive claims ("never" vs "sometimes")
  - Direct negations
  - Incompatible facts
  """
  @spec detect_logical_contradictions([map()]) :: {:ok, [contradiction()]} | {:error, term()}
  def detect_logical_contradictions([]) do
    Logger.info("Logical contradiction detection: empty timeline")
    {:ok, []}
  end

  @spec detect_logical_contradictions(term()) :: term()
  def detect_logical_contradictions(timeline) do
    Logger.info("Logical contradiction detection: #{length(timeline)} timeline entries")

    # Build prompt for logical analysis
    statements =
      timeline
      |> Enum.with_index(1)
      |> Enum.map_join("\n", fn {entry, idx} ->
        """
        [#{idx}] Source: #{entry.source_id}
        Statement: #{String.slice(entry.text || "", 0, 500)}
        """
      end)

    prompt = """
    Analyze the following statements for logical contradictions.

    Statements:
    #{statements}

    Detect contradictions where:
    - Mutually exclusive claims (e.g., "I never met her" vs "We talked last week")
    - Direct negations (e.g., "It happened" vs "It never happened")
    - Incompatible facts that cannot both be true

    Return a JSON array of contradictions in this format:
    [
      {
        "id": "logic-contradiction-1",
        "type": "logical",
        "statement_a": {"source_id": "entry-1", "excerpt": "excerpt from first statement"},
        "statement_b": {"source_id": "entry-2", "excerpt": "excerpt from second statement"},
        "explanation": "Detailed explanation of the logical incompatibility",
        "severity": "high",
        "citations": [{"source_id": "entry-1", "char_range": [0, 100]}]
      }
    ]

    If no contradictions found, return empty array: []
    """

    case call_llm_for_detection(prompt, "anthropic/claude-3.5-sonnet") do
      {:ok, contradictions} when is_list(contradictions) ->
        Logger.info("Found #{length(contradictions)} logical contradictions")
        {:ok, contradictions}

      {:ok, _} ->
        Logger.warning("LLM returned non-list response for logical detection")
        {:ok, []}

      {:error, reason} ->
        Logger.error("Logical contradiction detection failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Detects semantic contradictions (value/commitment shifts).

  Looks for:
  - Changing commitments without explanation
  - Value shifts
  - Inconsistent preferences
  """
  @spec detect_semantic_contradictions([map()]) :: {:ok, [contradiction()]} | {:error, term()}
  def detect_semantic_contradictions([]) do
    Logger.info("Semantic contradiction detection: empty timeline")
    {:ok, []}
  end

  @spec detect_semantic_contradictions(term()) :: term()
  def detect_semantic_contradictions(timeline) do
    Logger.info("Semantic contradiction detection: #{length(timeline)} timeline entries")

    # Build prompt for semantic analysis
    statements =
      timeline
      |> Enum.with_index(1)
      |> Enum.map_join("\n", fn {entry, idx} ->
        """
        [#{idx}] #{entry.timestamp} - Source: #{entry.source_id}
        Statement: #{String.slice(entry.text || "", 0, 500)}
        """
      end)

    prompt = """
    Analyze the following statements over time for semantic contradictions.

    Timeline of statements:
    #{statements}

    Detect contradictions where:
    - Values or commitments change without explanation
    - Preferences shift inconsistently
    - Core beliefs contradict over time
    - Priorities or positions reverse without justification

    Return a JSON array of contradictions in this format:
    [
      {
        "id": "semantic-contradiction-1",
        "type": "semantic",
        "statement_a": {"source_id": "entry-1", "excerpt": "earlier commitment or value"},
        "statement_b": {"source_id": "entry-2", "excerpt": "later contradictory position"},
        "explanation": "Detailed explanation of the value/commitment shift",
        "severity": "medium",
        "citations": [{"source_id": "entry-1", "char_range": [0, 100]}]
      }
    ]

    If no contradictions found, return empty array: []
    """

    case call_llm_for_detection(prompt, "anthropic/claude-3.5-sonnet") do
      {:ok, contradictions} when is_list(contradictions) ->
        Logger.info("Found #{length(contradictions)} semantic contradictions")
        {:ok, contradictions}

      {:ok, _} ->
        Logger.warning("LLM returned non-list response for semantic detection")
        {:ok, []}

      {:error, reason} ->
        Logger.error("Semantic contradiction detection failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Detects behavioral contradictions (actions vs stated intentions).

  Looks for:
  - Actions contradicting stated plans
  - Behavior inconsistent with values
  - Broken commitments
  """
  @spec detect_behavioral_contradictions([map()]) :: {:ok, [contradiction()]} | {:error, term()}
  def detect_behavioral_contradictions([]) do
    Logger.info("Behavioral contradiction detection: empty timeline")
    {:ok, []}
  end

  @spec detect_behavioral_contradictions(term()) :: term()
  def detect_behavioral_contradictions(timeline) do
    Logger.info("Behavioral contradiction detection: #{length(timeline)} timeline entries")

    # Build prompt for behavioral analysis
    statements =
      timeline
      |> Enum.with_index(1)
      |> Enum.map_join("\n", fn {entry, idx} ->
        """
        [#{idx}] #{entry.timestamp} - Source: #{entry.source_id}
        Statement: #{String.slice(entry.text || "", 0, 500)}
        """
      end)

    prompt = """
    Analyze the following statements over time for behavioral contradictions.

    Timeline of statements:
    #{statements}

    Detect contradictions where:
    - Actions contradict stated plans or intentions
    - Behavior is inconsistent with stated values or principles
    - Commitments are broken without explanation
    - What person does differs from what they said they would do

    Return a JSON array of contradictions in this format:
    [
      {
        "id": "behavioral-contradiction-1",
        "type": "behavioral",
        "statement_a": {"source_id": "entry-1", "excerpt": "stated intention or commitment"},
        "statement_b": {"source_id": "entry-2", "excerpt": "contradictory action or behavior"},
        "explanation": "Detailed explanation of how the action contradicts the stated intention",
        "severity": "medium",
        "citations": [{"source_id": "entry-1", "char_range": [0, 100]}]
      }
    ]

    If no contradictions found, return empty array: []
    """

    case call_llm_for_detection(prompt, "anthropic/claude-3.5-sonnet") do
      {:ok, contradictions} when is_list(contradictions) ->
        Logger.info("Found #{length(contradictions)} behavioral contradictions")
        {:ok, contradictions}

      {:ok, _} ->
        Logger.warning("LLM returned non-list response for behavioral detection")
        {:ok, []}

      {:error, reason} ->
        Logger.error("Behavioral contradiction detection failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Helper function for LLM-based contradiction detection
  defp call_llm_for_detection(prompt, model) do
    messages = [
      %{role: "user", content: prompt}
    ]

    opts = [
      model: model,
      stream?: false,
      params: %{
        max_tokens: 4096,
        temperature: 0.3
      }
    ]

    # Call LLM via same infrastructure as call_llm/2
    try do
      case apply(PrismaticWeb.LLM.Orchestrator, :chat, [messages, opts]) do
        {:ok, response} when is_binary(response) ->
          parse_contradiction_response(response)

        {:error, reason} ->
          {:error, {:llm_error, reason}}
      end
    rescue
      UndefinedFunctionError ->
        Logger.error("PrismaticWeb.LLM.Orchestrator not available")
        {:error, :orchestrator_unavailable}
    end
  end

  defp parse_contradiction_response(response) when is_binary(response) do
    # Extract JSON from response (LLM might wrap it in markdown code blocks)
    json_str =
      response
      |> String.replace(~r/```json\n/, "")
      |> String.replace(~r/```\n?/, "")
      |> String.trim()

    case Jason.decode(json_str, keys: :atoms) do
      {:ok, contradictions} when is_list(contradictions) ->
        {:ok, contradictions}

      {:ok, _} ->
        Logger.warning("LLM response was not a list")
        {:ok, []}

      {:error, reason} ->
        Logger.error("Failed to parse contradiction response: #{inspect(reason)}")
        {:error, {:json_parse_error, reason}}
    end
  end

  defp parse_contradiction_response(_), do: {:error, :invalid_llm_response}
end
