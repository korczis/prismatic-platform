defmodule PrismaticEvil.Config do
  @moduledoc """
  Configuration module for Prismatic Evil - Data-Driven Pattern Loading

  Loads pattern definitions from priv/data JSON files and provides
  runtime configuration for analysis modules.

  ## Data Sources

  All pattern definitions are loaded from JSON files in `priv/data/`:
  - `cognitive_biases.json` - Cognitive bias definitions and exploitation vectors
  - `manipulation_techniques.json` - Manipulation technique catalog
  - `deception_patterns.json` - Deception pattern taxonomy
  - `epistemic_attacks.json` - Epistemic attack definitions
  - `countermeasures.json` - Defense mechanism catalog

  ## Configuration

  Module behavior can be configured via application environment:

      config :prismatic_evil,
        analysis_depth: :standard,
        confidence_threshold: 0.6,
        enable_bifurcation_integration: true,
        enable_audit_logging: true,
        pattern_cache_ttl: :timer.hours(1)

  ## Integration Points

  - `PrismaticBifurcation` - Decision path corruption analysis
  - `PrismaticEpistemic` - Knowledge structure integration
  - `PrismaticBlackboard` - Shared state coordination
  - `PrismaticAudit` - Research audit trails
  """

  @priv_dir :code.priv_dir(:prismatic_evil)

  @type bias_definition :: %{
          id: String.t(),
          name: String.t(),
          name_cs: String.t(),
          category: String.t(),
          description: String.t(),
          exploitation_vectors: [String.t()],
          detection_markers: [String.t()],
          linguistic_patterns: [String.t()],
          countermeasures: [String.t()],
          severity_weight: float(),
          detection_difficulty: float()
        }

  @type technique_definition :: %{
          id: String.t(),
          name: String.t(),
          category: String.t(),
          attack_sequence: [String.t()],
          detection_markers: [String.t()],
          countermeasures: [String.t()],
          effectiveness_rating: float()
        }

  @type pattern_definition :: %{
          id: String.t(),
          name: String.t(),
          category: String.t(),
          detection_difficulty: float(),
          linguistic_markers: map(),
          behavioral_markers: [String.t()],
          detection_strategies: [String.t()]
        }

  @doc """
  Returns all cognitive bias definitions loaded from priv/data.
  """
  @spec cognitive_biases() :: [bias_definition()]
  def cognitive_biases do
    load_json_data("cognitive_biases.json")
    |> Map.get("biases", [])
    |> Enum.map(&atomize_keys/1)
  end

  @doc """
  Returns a specific cognitive bias by ID.
  """
  @spec get_bias(String.t()) :: bias_definition() | nil
  def get_bias(id) do
    cognitive_biases()
    |> Enum.find(&(&1.id == id))
  end

  @doc """
  Returns biases in a specific category.
  """
  @spec biases_by_category(String.t()) :: [bias_definition()]
  def biases_by_category(category) do
    cognitive_biases()
    |> Enum.filter(&(&1.category == category))
  end

  @doc """
  Returns all manipulation technique definitions.
  """
  @spec manipulation_techniques() :: [technique_definition()]
  def manipulation_techniques do
    load_json_data("manipulation_techniques.json")
    |> Map.get("techniques", [])
    |> Enum.map(&atomize_keys/1)
  end

  @doc """
  Returns a specific manipulation technique by ID.
  """
  @spec get_technique(String.t()) :: technique_definition() | nil
  def get_technique(id) do
    manipulation_techniques()
    |> Enum.find(&(&1.id == id))
  end

  @doc """
  Returns techniques in a specific category.
  """
  @spec techniques_by_category(String.t()) :: [technique_definition()]
  def techniques_by_category(category) do
    manipulation_techniques()
    |> Enum.filter(&(&1.category == category))
  end

  @doc """
  Returns all deception pattern definitions.
  """
  @spec deception_patterns() :: [pattern_definition()]
  def deception_patterns do
    load_json_data("deception_patterns.json")
    |> Map.get("patterns", [])
    |> Enum.map(&atomize_keys/1)
  end

  @doc """
  Returns a specific deception pattern by ID.
  """
  @spec get_pattern(String.t()) :: pattern_definition() | nil
  def get_pattern(id) do
    deception_patterns()
    |> Enum.find(&(&1.id == id))
  end

  @doc """
  Returns all linguistic patterns for detection.
  Aggregates patterns from all data sources.
  """
  @spec all_linguistic_patterns() :: %{atom() => [String.t()]}
  def all_linguistic_patterns do
    bias_patterns =
      cognitive_biases()
      |> Enum.flat_map(fn bias ->
        patterns = bias[:linguistic_patterns] || []
        Enum.map(patterns, &{String.to_atom(bias.id), &1})
      end)
      |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))

    technique_patterns =
      manipulation_techniques()
      |> Enum.flat_map(fn tech ->
        patterns = tech[:linguistic_patterns] || []
        Enum.map(patterns, &{String.to_atom(tech.id), &1})
      end)
      |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))

    Map.merge(bias_patterns, technique_patterns)
  end

  @doc """
  Returns category metadata for all data sources.
  """
  @spec categories() :: map()
  def categories do
    %{
      biases: load_json_data("cognitive_biases.json") |> Map.get("categories", %{}),
      techniques: load_json_data("manipulation_techniques.json") |> Map.get("categories", %{}),
      patterns: load_json_data("deception_patterns.json") |> Map.get("categories", %{})
    }
  end

  @doc """
  Returns application configuration with defaults.
  """
  @spec app_config() :: keyword()
  def app_config do
    [
      analysis_depth: Application.get_env(:prismatic_evil, :analysis_depth, :standard),
      confidence_threshold: Application.get_env(:prismatic_evil, :confidence_threshold, 0.6),
      enable_bifurcation_integration:
        Application.get_env(:prismatic_evil, :enable_bifurcation_integration, true),
      enable_audit_logging: Application.get_env(:prismatic_evil, :enable_audit_logging, true),
      pattern_cache_ttl:
        Application.get_env(:prismatic_evil, :pattern_cache_ttl, :timer.hours(1)),
      max_concurrent_analyses:
        Application.get_env(:prismatic_evil, :max_concurrent_analyses, 10)
    ]
  end

  @doc """
  Returns integration configuration for umbrella dependencies.
  """
  @spec integration_config() :: map()
  def integration_config do
    %{
      bifurcation: %{
        enabled: app_config()[:enable_bifurcation_integration],
        module: PrismaticBifurcation,
        decision_analysis: true,
        path_corruption_tracking: true
      },
      epistemic: %{
        enabled: true,
        module: PrismaticEpistemic,
        knowledge_structure_analysis: true,
        corruption_detection: true
      },
      logic: %{
        enabled: true,
        module: PrismaticLogic,
        fallacy_detection: true,
        formal_verification: true
      },
      deduction: %{
        enabled: true,
        module: PrismaticDeduction,
        reasoning_analysis: true,
        inference_tracking: true
      },
      manipulation: %{
        enabled: true,
        module: PrismaticManipulation,
        technique_correlation: true,
        influence_mapping: true
      },
      blackboard: %{
        enabled: true,
        module: PrismaticBlackboard,
        shared_state: true,
        multi_agent_coordination: true
      },
      audit: %{
        enabled: app_config()[:enable_audit_logging],
        module: PrismaticAudit,
        research_trail: true,
        forensic_logging: true
      }
    }
  end

  @doc """
  Returns severity weight configuration for pattern types.
  """
  @spec severity_weights() :: %{atom() => float()}
  def severity_weights do
    %{
      fabrication: 0.95,
      gaslighting_systematic: 0.95,
      authority_impersonation: 0.85,
      confirmation_bias: 0.85,
      social_proof_manufacturing: 0.80,
      affect_heuristic: 0.80,
      scarcity_fabrication: 0.75,
      anchoring_bias: 0.75,
      foot_in_door: 0.70,
      door_in_face: 0.70,
      framing_effect: 0.80,
      paltering: 0.85,
      omission: 0.80,
      exaggeration: 0.60,
      minimization: 0.60
    }
  end

  @doc """
  Returns detection difficulty configuration.
  """
  @spec detection_difficulties() :: %{atom() => float()}
  def detection_difficulties do
    cognitive_biases()
    |> Enum.map(&{String.to_atom(&1.id), &1.detection_difficulty})
    |> Map.new()
    |> Map.merge(
      manipulation_techniques()
      |> Enum.map(&{String.to_atom(&1.id), &1[:detection_difficulty] || 0.5})
      |> Map.new()
    )
  end

  # Private Functions

  defp load_json_data(filename) do
    path = Path.join([@priv_dir, "data", filename])

    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} -> data
          {:error, _} -> %{}
        end

      {:error, _} ->
        # Return empty structure if file doesn't exist yet
        %{}
    end
  end

  defp atomize_keys(map) when is_map(map) do
    map
    |> Enum.map(fn
      {k, v} when is_binary(k) -> {String.to_atom(k), atomize_keys(v)}
      {k, v} -> {k, atomize_keys(v)}
    end)
    |> Map.new()
  end

  defp atomize_keys(list) when is_list(list) do
    Enum.map(list, &atomize_keys/1)
  end

  defp atomize_keys(value), do: value
end
