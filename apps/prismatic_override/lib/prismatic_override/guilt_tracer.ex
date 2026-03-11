defmodule PrismaticOverride.GuiltTracer do
  @moduledoc """
  Traces guilt displacement mechanisms to EXPOSE their patterns.

  This module identifies how guilt and responsibility are being:
  - Shifted to others
  - Deflected through justification
  - Diffused across groups
  - Displaced onto victims
  - Externalized to circumstances

  ## Purpose

  The tracer EXPOSES guilt displacement, it does not facilitate it.
  By making displacement visible, it enables accountability.

  ## Displacement Patterns

  1. **Blame Attribution** - Shifting blame to others
  2. **Victim Blaming** - Holding victims responsible
  3. **Circumstantial Deflection** - Blaming external factors
  4. **Authority Delegation** - Passing responsibility upward
  5. **Collective Diffusion** - Spreading blame across groups
  6. **Temporal Displacement** - Blaming past decisions
  7. **Structural Excuse** - Blaming systems or processes
  8. **Role-Based Deflection** - "Just doing my job"
  """

  require Logger

  alias PrismaticOverride.Ethics

  @type trace_result :: %{
          displacement_detected: boolean(),
          patterns: [displacement_pattern()],
          responsibility_map: responsibility_map(),
          original_source: map() | nil,
          displacement_chain: [chain_link()],
          accountability_gaps: [String.t()],
          exposure_recommendations: [String.t()]
        }

  @type displacement_pattern :: %{
          type: displacement_type(),
          evidence: [String.t()],
          target: String.t(),
          confidence: float()
        }

  @type displacement_type ::
          :blame_attribution
          | :victim_blaming
          | :circumstantial_deflection
          | :authority_delegation
          | :collective_diffusion
          | :temporal_displacement
          | :structural_excuse
          | :role_based_deflection

  @type responsibility_map :: %{
          claimed: [String.t()],
          actual: [String.t()],
          displaced_to: [String.t()],
          accountability_score: float()
        }

  @type chain_link :: %{
          from: String.t(),
          to: String.t(),
          mechanism: displacement_type(),
          strength: float()
        }

  # Displacement patterns with linguistic markers
  @displacement_patterns %{
    blame_attribution: %{
      markers: [
        "it was their fault",
        "they caused",
        "blame lies with",
        "responsible party is",
        "they made us"
      ],
      target_type: :external_agent,
      severity: 0.7
    },
    victim_blaming: %{
      markers: [
        "they asked for it",
        "brought it on themselves",
        "should have known",
        "their own fault",
        "provoked",
        "deserved"
      ],
      target_type: :victim,
      severity: 0.9
    },
    circumstantial_deflection: %{
      markers: [
        "circumstances forced",
        "situation required",
        "environment demanded",
        "conditions made",
        "context dictated"
      ],
      target_type: :circumstance,
      severity: 0.5
    },
    authority_delegation: %{
      markers: [
        "orders from above",
        "management decided",
        "leadership required",
        "policy mandated",
        "chain of command"
      ],
      target_type: :authority,
      severity: 0.6
    },
    collective_diffusion: %{
      markers: [
        "everyone agreed",
        "team decision",
        "we all",
        "collective choice",
        "group consensus",
        "nobody objected"
      ],
      target_type: :collective,
      severity: 0.6
    },
    temporal_displacement: %{
      markers: [
        "past decisions",
        "historical reasons",
        "inherited problem",
        "legacy issue",
        "before my time"
      ],
      target_type: :past,
      severity: 0.5
    },
    structural_excuse: %{
      markers: [
        "system requires",
        "process demands",
        "structure forces",
        "institution mandates",
        "bureaucracy"
      ],
      target_type: :structure,
      severity: 0.6
    },
    role_based_deflection: %{
      markers: [
        "just my job",
        "role requires",
        "position demands",
        "job description",
        "professional duty"
      ],
      target_type: :role,
      severity: 0.7
    }
  }

  @doc """
  Traces guilt displacement mechanisms in the provided structure.

  ## Parameters
  - `structure` - Blame/responsibility structure to analyze:
    - `:actors` - People or entities involved
    - `:actions` - Actions taken
    - `:justifications` - Stated justifications
    - `:blame_statements` - Explicit blame attributions
  - `opts` - Tracing options

  ## Returns
  Trace showing guilt displacement patterns and their origins.
  """
  @spec trace(map(), keyword()) :: {:ok, trace_result()} | {:error, term()}
  def trace(structure, _opts \\ []) do
    with :ok <- Ethics.validate_detection_only_mode(),
         {:ok, validated} <- validate_structure(structure) do
      Logger.debug("[GuiltTracer] Tracing guilt displacement patterns")

      # Extract content for analysis
      content = extract_content(validated)

      # Detect displacement patterns
      patterns = detect_displacement_patterns(content)

      # Build responsibility map
      responsibility_map = build_responsibility_map(validated, patterns)

      # Trace displacement chain
      chain = trace_displacement_chain(validated, patterns)

      # Identify accountability gaps
      gaps = identify_accountability_gaps(responsibility_map, patterns)

      # Generate exposure recommendations
      recommendations = generate_exposure_recommendations(patterns, gaps)

      result = %{
        displacement_detected: length(patterns) > 0,
        patterns: patterns,
        responsibility_map: responsibility_map,
        original_source: find_original_source(chain),
        displacement_chain: chain,
        accountability_gaps: gaps,
        exposure_recommendations: recommendations,
        traced_at: DateTime.utc_now(),
        trace_mode: :exposure_only
      }

      Logger.info("[GuiltTracer] Found #{length(patterns)} displacement patterns")

      {:ok, result}
    end
  end

  @doc """
  Returns all displacement patterns with their markers.

  Exposed for transparency.
  """
  @spec list_patterns() :: map()
  def list_patterns, do: @displacement_patterns

  @doc """
  Calculates an accountability score for a given structure.

  Score ranges from 0.0 (no accountability) to 1.0 (full accountability).
  """
  @spec calculate_accountability_score(map()) :: float()
  def calculate_accountability_score(structure) do
    case trace(structure) do
      {:ok, result} ->
        result.responsibility_map.accountability_score

      {:error, _} ->
        0.0
    end
  end

  # Private functions

  defp validate_structure(structure) when is_map(structure) do
    validated =
      structure
      |> Map.put_new(:actors, [])
      |> Map.put_new(:actions, [])
      |> Map.put_new(:justifications, [])
      |> Map.put_new(:blame_statements, [])

    {:ok, validated}
  end

  defp validate_structure(_), do: {:error, :invalid_structure}

  defp extract_content(structure) do
    [
      Map.get(structure, :justifications) |> Enum.join(" "),
      Map.get(structure, :blame_statements) |> Enum.join(" "),
      Map.get(structure, :actions) |> Enum.map(&to_string/1) |> Enum.join(" ")
    ]
    |> Enum.join(" ")
    |> String.downcase()
  end

  defp detect_displacement_patterns(content) do
    @displacement_patterns
    |> Enum.map(fn {type, config} ->
      matches = find_matches(content, config.markers)

      %{
        type: type,
        evidence: matches,
        target: Atom.to_string(config.target_type),
        confidence: calculate_confidence(matches, config.severity)
      }
    end)
    |> Enum.filter(&(&1.confidence > 0.2))
    |> Enum.sort_by(& &1.confidence, :desc)
  end

  defp find_matches(content, markers) do
    markers
    |> Enum.filter(&String.contains?(content, String.downcase(&1)))
  end

  defp calculate_confidence(matches, severity) do
    base = min(length(matches) * 0.3, 1.0)
    Float.round(base * severity, 3)
  end

  defp build_responsibility_map(structure, patterns) do
    actors = structure[:actors] || []
    displaced_to = patterns |> Enum.map(& &1.target) |> Enum.uniq()

    # Calculate accountability based on displacement
    displacement_count = length(patterns)

    accountability_score =
      cond do
        displacement_count == 0 -> 1.0
        displacement_count == 1 -> 0.7
        displacement_count == 2 -> 0.5
        displacement_count >= 3 -> 0.3
        true -> 0.5
      end

    %{
      claimed: actors,
      actual: actors,
      displaced_to: displaced_to,
      accountability_score: accountability_score
    }
  end

  defp trace_displacement_chain(structure, patterns) do
    actors = structure[:actors] || ["unknown"]
    primary_actor = List.first(actors) || "unknown"

    patterns
    |> Enum.map(fn pattern ->
      %{
        from: primary_actor,
        to: pattern.target,
        mechanism: pattern.type,
        strength: pattern.confidence
      }
    end)
  end

  defp find_original_source(chain) do
    case chain do
      [] ->
        nil

      [first | _] ->
        %{
          entity: first.from,
          displaced_via: Enum.map(chain, & &1.mechanism)
        }
    end
  end

  defp identify_accountability_gaps(responsibility_map, patterns) do
    base_gaps =
      if responsibility_map.accountability_score < 0.7 do
        ["Primary accountability is unclear or displaced"]
      else
        []
      end

    pattern_gaps =
      patterns
      |> Enum.flat_map(fn pattern ->
        case pattern.type do
          :collective_diffusion ->
            ["Individual responsibility hidden behind group decision"]

          :authority_delegation ->
            ["Accountability delegated upward without clear acceptance"]

          :structural_excuse ->
            ["System blamed without identifying decision-makers"]

          :temporal_displacement ->
            ["Past blamed without current accountability"]

          :role_based_deflection ->
            ["Role used to avoid personal responsibility"]

          _ ->
            []
        end
      end)

    Enum.uniq(base_gaps ++ pattern_gaps)
  end

  defp generate_exposure_recommendations(patterns, gaps) do
    base_recommendations = [
      "Document clear chain of responsibility",
      "Identify specific individuals with decision authority",
      "Record who approved each significant action"
    ]

    pattern_recommendations =
      patterns
      |> Enum.flat_map(fn pattern ->
        case pattern.type do
          :victim_blaming ->
            [
              "CRITICAL: Victim-blaming detected - redirect focus to actor responsibility",
              "Document harm caused regardless of victim characteristics"
            ]

          :collective_diffusion ->
            [
              "Break down group decision to individual contributions",
              "Identify who proposed, who approved, who executed"
            ]

          :authority_delegation ->
            [
              "Verify if authority actually mandated the action",
              "Document what authority was consulted and what was decided independently"
            ]

          :structural_excuse ->
            [
              "Identify who created or maintains the structure",
              "Document who has power to change the process"
            ]

          _ ->
            []
        end
      end)

    gap_recommendations =
      gaps
      |> Enum.map(fn gap -> "Address gap: #{gap}" end)

    Enum.uniq(base_recommendations ++ pattern_recommendations ++ gap_recommendations)
  end
end
