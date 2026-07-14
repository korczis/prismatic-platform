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
  alias Prismatic.PromptLibrary.Renderer
  alias Prismatic.PromptLibrary.SeedLoader
  alias Prismatic.PromptLibrary.Version
  alias Prismatic.Trust.Prompts.ContradictionAnalyzer

  # Canonical Prompt Library seed backing the four detect_*_contradictions/1
  # prompts (render-only migration; see build_*_detection_prompt/1 below).
  @detection_seed_slug "epistemic-detect-contradictions-by-type"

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

    prompt = build_temporal_detection_prompt(timeline)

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

    prompt = build_logical_detection_prompt(timeline)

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

    prompt = build_semantic_detection_prompt(timeline)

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

    prompt = build_behavioral_detection_prompt(timeline)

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

  # --- detection prompt builders (one per contradiction type) ---
  #
  # These are `@doc false` public functions (not private) so the characterization
  # test can assert their exact rendered output directly. They author the prompt
  # text ONCE via the canonical Prompt Library seed
  # `epistemic-detect-contradictions-by-type` rendered through
  # `Prismatic.PromptLibrary.Renderer` (see `render_detection_prompt/1`); the
  # per-type Elixir-side formatting of the timeline block and the type-specific
  # constants are passed in as opaque variable values, so the rendered string is
  # byte-identical to the previous inline-heredoc implementation.

  @doc false
  @spec build_temporal_detection_prompt([map()]) :: String.t()
  def build_temporal_detection_prompt(timeline) do
    # Build prompt for temporal analysis. The per-entry timeline formatting stays
    # caller-side (the template treats timeline_text as an opaque block).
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

    render_detection_prompt(%{
      "analysis_target" => "timeline for temporal contradictions",
      "timeline_label" => "Timeline entries",
      "timeline_text" => timeline_text,
      "detection_rules" =>
        "- Same person/entity appears in multiple places at same time\n" <>
          "- Events have impossible chronology (effect before cause)\n" <>
          "- Time ranges overlap impossibly",
      "example_id_prefix" => "temp",
      "contradiction_type" => "temporal",
      "excerpt_a" => "excerpt from first entry",
      "excerpt_b" => "excerpt from second entry",
      "explanation_text" => "Detailed explanation of the temporal impossibility",
      "example_severity" => "high"
    })
  end

  @doc false
  @spec build_logical_detection_prompt([map()]) :: String.t()
  def build_logical_detection_prompt(timeline) do
    # Build prompt for logical analysis (statements only, no timestamp).
    statements =
      timeline
      |> Enum.with_index(1)
      |> Enum.map_join("\n", fn {entry, idx} ->
        """
        [#{idx}] Source: #{entry.source_id}
        Statement: #{String.slice(entry.text || "", 0, 500)}
        """
      end)

    render_detection_prompt(%{
      "analysis_target" => "statements for logical contradictions",
      "timeline_label" => "Statements",
      "timeline_text" => statements,
      "detection_rules" =>
        "- Mutually exclusive claims (e.g., \"I never met her\" vs \"We talked last week\")\n" <>
          "- Direct negations (e.g., \"It happened\" vs \"It never happened\")\n" <>
          "- Incompatible facts that cannot both be true",
      "example_id_prefix" => "logic",
      "contradiction_type" => "logical",
      "excerpt_a" => "excerpt from first statement",
      "excerpt_b" => "excerpt from second statement",
      "explanation_text" => "Detailed explanation of the logical incompatibility",
      "example_severity" => "high"
    })
  end

  @doc false
  @spec build_semantic_detection_prompt([map()]) :: String.t()
  def build_semantic_detection_prompt(timeline) do
    # Build prompt for semantic analysis (timestamp + source on one line).
    statements =
      timeline
      |> Enum.with_index(1)
      |> Enum.map_join("\n", fn {entry, idx} ->
        """
        [#{idx}] #{entry.timestamp} - Source: #{entry.source_id}
        Statement: #{String.slice(entry.text || "", 0, 500)}
        """
      end)

    render_detection_prompt(%{
      "analysis_target" => "statements over time for semantic contradictions",
      "timeline_label" => "Timeline of statements",
      "timeline_text" => statements,
      "detection_rules" =>
        "- Values or commitments change without explanation\n" <>
          "- Preferences shift inconsistently\n" <>
          "- Core beliefs contradict over time\n" <>
          "- Priorities or positions reverse without justification",
      "example_id_prefix" => "semantic",
      "contradiction_type" => "semantic",
      "excerpt_a" => "earlier commitment or value",
      "excerpt_b" => "later contradictory position",
      "explanation_text" => "Detailed explanation of the value/commitment shift",
      "example_severity" => "medium"
    })
  end

  @doc false
  @spec build_behavioral_detection_prompt([map()]) :: String.t()
  def build_behavioral_detection_prompt(timeline) do
    # Build prompt for behavioral analysis (same per-entry format as semantic).
    statements =
      timeline
      |> Enum.with_index(1)
      |> Enum.map_join("\n", fn {entry, idx} ->
        """
        [#{idx}] #{entry.timestamp} - Source: #{entry.source_id}
        Statement: #{String.slice(entry.text || "", 0, 500)}
        """
      end)

    render_detection_prompt(%{
      "analysis_target" => "statements over time for behavioral contradictions",
      "timeline_label" => "Timeline of statements",
      "timeline_text" => statements,
      "detection_rules" =>
        "- Actions contradict stated plans or intentions\n" <>
          "- Behavior is inconsistent with stated values or principles\n" <>
          "- Commitments are broken without explanation\n" <>
          "- What person does differs from what they said they would do",
      "example_id_prefix" => "behavioral",
      "contradiction_type" => "behavioral",
      "excerpt_a" => "stated intention or commitment",
      "excerpt_b" => "contradictory action or behavior",
      "explanation_text" =>
        "Detailed explanation of how the action contradicts the stated intention",
      "example_severity" => "medium"
    })
  end

  # Renders the canonical detection seed's single user template with the supplied
  # per-type variables and returns the user message content string. The seed
  # declares exactly one (user) message and only {{identifier}} substitution, so
  # a successful render always yields `[%{role: :user, content: ...}]`; any other
  # outcome is a seed/config defect and is surfaced loudly (this path is fully
  # covered by ContradictionEngineTest against byte-exact golden prompts).
  defp render_detection_prompt(variables) do
    {:ok, [%{role: :user, content: content}]} =
      Renderer.render(detection_prompt_version(), variables, [])

    content
  end

  # Builds an in-memory %Version{} from the canonical seed JSON (no DB row
  # required). The Renderer only reads the four template fields plus
  # variable_schema, so we populate exactly those from the loaded seed. The seed
  # is authoritative for the template text — it is never duplicated in Elixir.
  defp detection_prompt_version do
    path = Path.join(SeedLoader.seeds_dir(), "#{@detection_seed_slug}.json")
    {:ok, %{version: version_attrs}} = SeedLoader.load_seed_file(path)

    %Version{
      system_template: version_attrs["system_template"],
      developer_template: version_attrs["developer_template"],
      user_template: version_attrs["user_template"],
      assistant_prefill_template: version_attrs["assistant_prefill_template"],
      variable_schema: version_attrs["variable_schema"] || %{}
    }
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
