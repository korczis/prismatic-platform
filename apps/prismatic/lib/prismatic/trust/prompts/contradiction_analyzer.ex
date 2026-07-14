defmodule Prismatic.Trust.Prompts.ContradictionAnalyzer do
  @moduledoc """
  Production-ready LLM prompt templates for epistemic consistency analysis.

  Generates structured prompts for detecting contradictions, temporal conflicts,
  and trust decay patterns in evidence timelines.

  ## Output Format

  All prompts return structured JSON responses with:
  - Consistency scores (0.0 - 1.0)
  - Trust shift deltas (-1.0 to 1.0)
  - Contradiction listings with citations
  - Timeline findings
  - Practical recommendations

  ## Language

  Default output language: Czech (cs)
  Supports: cs, en, sk

  ## Render-only migration

  `build_prompt/4` renders through the canonical Prompt Library
  (`Prismatic.PromptLibrary.Renderer`) against the `epistemic-contradiction-analysis`
  seed rather than constructing the prompt via inline string interpolation. The
  system/developer templates are static (authored once in the seed, not
  duplicated here); `format_timeline/1` and `format_artifacts/1` stay in Elixir
  and are passed to the Renderer as opaque pre-formatted text blocks, since list
  iteration is outside the Renderer's flat `{{identifier}}` substitution model.
  This is a render-only migration: byte-identical output to the previous
  implementation is characterization-tested in `contradiction_analyzer_test.exs`.
  """

  alias Prismatic.PromptLibrary.Renderer
  alias Prismatic.PromptLibrary.SeedLoader
  alias Prismatic.PromptLibrary.Version

  @analysis_seed_slug "epistemic-contradiction-analysis"

  # The system/developer prompt text (Czech-language analyst instructions +
  # JSON output schema) now lives exactly once, in the
  # epistemic-contradiction-analysis seed's system_template/developer_template
  # -- not duplicated here as module attributes.

  @type timeline_entry :: %{
          source_id: String.t(),
          timestamp: String.t(),
          text: String.t(),
          metadata: map()
        }

  @type artifact :: %{
          source_id: String.t(),
          kind: String.t(),
          text: String.t(),
          metadata: map()
        }

  @type policy :: %{
          framing: String.t(),
          tone: String.t(),
          language: String.t()
        }

  @doc """
  Builds complete prompt for contradiction analysis.

  ## Parameters

    - question: User's specific question (e.g., "Je tu rozpor v datu setkání?")
    - timeline: List of timeline entries with timestamps and text
    - artifacts: Optional list of artifacts (OCR, URL extracts, etc.)
    - policy: Optional policy configuration

  ## Returns

  Map with:
    - :system - System prompt
    - :developer - Developer instructions with schema
    - :user - Formatted user prompt

  ## Example

      iex> timeline = [
      ...>   %{source_id: "msg-1", timestamp: "2025-10-20T10:00:00+02:00",
      ...>     text: "Sešli jsme se v pondělí.", metadata: %{}},
      ...>   %{source_id: "msg-2", timestamp: "2025-10-21T09:05:00+02:00",
      ...>     text: "To setkání proběhlo v úterý.", metadata: %{}}
      ...> ]
      iex> prompt = Prismatic.Trust.Prompts.ContradictionAnalyzer.build_prompt("Je tu rozpor v datu setkání?", timeline)
      iex> Enum.sort(Map.keys(prompt))
      [:developer, :system, :user]
  """
  @spec build_prompt(
          question :: String.t(),
          timeline :: [timeline_entry()],
          artifacts :: [artifact()],
          policy :: policy()
        ) :: %{system: String.t(), developer: String.t(), user: String.t()}
  @spec build_prompt(term(), term(), term()) :: term()
  def build_prompt(question, timeline, artifacts \\ [], policy \\ default_policy()) do
    variables = %{
      "question" => question,
      "framing" => policy.framing,
      "tone" => policy.tone,
      "language" => policy.language,
      "timeline" => format_timeline(timeline),
      "artifacts" => format_artifacts(artifacts)
    }

    # The seed declares system/developer/user templates (no assistant
    # prefill), and Renderer guarantees roles are always emitted in that
    # fixed order, so a successful render always yields exactly this
    # 3-element shape; anything else is a seed/config defect that should
    # crash loudly rather than be silently worked around.
    {:ok,
     [
       %{role: :system, content: system},
       %{role: :developer, content: developer},
       %{role: :user, content: user}
     ]} = Renderer.render(analysis_version(), variables, [])

    %{system: system, developer: developer, user: user}
  end

  @doc """
  Returns default policy configuration.
  """
  @spec default_policy() :: policy()
  def default_policy do
    %{
      framing: "digital_consistency",
      tone: "neutral_probabilistic",
      language: "cs"
    }
  end

  defp format_timeline(timeline) do
    timeline
    |> Enum.map(fn entry ->
      """
        - source_id: "#{entry.source_id}"
          timestamp: "#{entry.timestamp}"
          text: "#{escape_text(entry.text)}"
      """
    end)
    |> Enum.join("\n")
  end

  defp format_artifacts([]), do: "  (none)"

  defp format_artifacts(artifacts) do
    artifacts
    |> Enum.map(fn artifact ->
      """
        - source_id: "#{artifact.source_id}"
          kind: "#{artifact.kind}"
          text: "#{escape_text(artifact.text)}"
      """
    end)
    |> Enum.join("\n")
  end

  defp escape_text(text) do
    text
    |> String.replace("\"", "\\\"")
    |> String.replace("\n", " ")
    |> String.slice(0, 500)
  end

  # Builds an in-memory %Version{} from the canonical seed JSON (no DB row
  # required) -- same pattern as ContradictionEngine.detection_prompt_version/0.
  defp analysis_version do
    path = Path.join(SeedLoader.seeds_dir(), "#{@analysis_seed_slug}.json")
    {:ok, %{version: version_attrs}} = SeedLoader.load_seed_file(path)

    %Version{
      system_template: version_attrs["system_template"],
      developer_template: version_attrs["developer_template"],
      user_template: version_attrs["user_template"],
      assistant_prefill_template: version_attrs["assistant_prefill_template"],
      variable_schema: version_attrs["variable_schema"] || %{}
    }
  end

  @doc """
  Validates LLM response against expected schema.

  ## Returns

    - {:ok, validated_response} - Response is valid JSON with required fields
    - {:error, reason} - Response is invalid or missing required fields
  """
  @spec validate_response(map()) :: {:ok, map()} | {:error, atom()}
  def validate_response(response) when is_map(response) do
    required_fields = [
      :summary,
      :consistency_score,
      :trust_shift_delta,
      :contradictions,
      :timeline_findings,
      :uncertainties,
      :recommendations,
      :risk_flags,
      :citations
    ]

    missing_fields =
      required_fields
      |> Enum.reject(&Map.has_key?(response, &1))

    if Enum.empty?(missing_fields) do
      validate_field_types(response)
    else
      {:error, {:missing_fields, missing_fields}}
    end
  end

  def validate_response(_), do: {:error, :invalid_format}

  defp validate_field_types(response) do
    with :ok <- validate_consistency_score(response.consistency_score),
         :ok <- validate_trust_shift_delta(response.trust_shift_delta),
         :ok <- validate_contradictions(response.contradictions),
         :ok <- validate_timeline_findings(response.timeline_findings) do
      {:ok, response}
    end
  end

  defp validate_consistency_score(score) when is_float(score) and score >= 0.0 and score <= 1.0,
    do: :ok

  defp validate_consistency_score(_), do: {:error, :invalid_consistency_score}

  defp validate_trust_shift_delta(delta) when is_float(delta) and delta >= -1.0 and delta <= 1.0,
    do: :ok

  defp validate_trust_shift_delta(_), do: {:error, :invalid_trust_shift_delta}

  defp validate_contradictions(contradictions) when is_list(contradictions), do: :ok
  defp validate_contradictions(_), do: {:error, :invalid_contradictions}

  defp validate_timeline_findings(findings) when is_list(findings), do: :ok
  defp validate_timeline_findings(_), do: {:error, :invalid_timeline_findings}

  @doc """
  Returns example prompts for testing and documentation.
  """
  @spec examples() :: [map()]
  def examples do
    [
      temporal_contradiction_example(),
      no_contradiction_example(),
      semantic_contradiction_example()
    ]
  end

  defp temporal_contradiction_example do
    %{
      name: "Temporal Contradiction",
      description: "Drobný časový rozpor v datu setkání",
      question: "Je tu rozpor v datu setkání?",
      timeline: [
        %{
          source_id: "msg-1",
          timestamp: "2025-10-20T10:00:00+02:00",
          text: "Sešli jsme se v pondělí v 18:00.",
          metadata: %{}
        },
        %{
          source_id: "msg-2",
          timestamp: "2025-10-21T09:05:00+02:00",
          text: "To setkání proběhlo v úterý večer.",
          metadata: %{}
        }
      ],
      artifacts: [],
      expected_contradictions: 1,
      expected_severity: "low"
    }
  end

  defp no_contradiction_example do
    %{
      name: "No Contradiction",
      description: "Vágní tvrzení bez prokazatelného rozporu",
      question: "Lže tady někdo o částce?",
      timeline: [
        %{
          source_id: "m1",
          timestamp: "2025-10-19T08:00:00+02:00",
          text: "Platba byla 'někdy v říjnu', přesná suma nevím.",
          metadata: %{}
        },
        %{
          source_id: "m2",
          timestamp: "2025-10-21T20:55:00+02:00",
          text: "Zaplatil jsem okolo 3000 Kč, nemám účtenku.",
          metadata: %{}
        }
      ],
      artifacts: [],
      expected_contradictions: 0,
      expected_consistency_score: 0.85
    }
  end

  defp semantic_contradiction_example do
    %{
      name: "Semantic Contradiction",
      description: "Sémantický rozpor v závazku",
      question: "Je tu rozpor v tom, co slíbil?",
      timeline: [
        %{
          source_id: "chat-1",
          timestamp: "2025-10-15T14:30:00+02:00",
          text: "Určitě ti zavolám každý večer.",
          metadata: %{}
        },
        %{
          source_id: "chat-2",
          timestamp: "2025-10-18T22:15:00+02:00",
          text: "Nemůžu volat každý den, to je nereálné.",
          metadata: %{}
        }
      ],
      artifacts: [],
      expected_contradictions: 1,
      expected_severity: "medium"
    }
  end
end
