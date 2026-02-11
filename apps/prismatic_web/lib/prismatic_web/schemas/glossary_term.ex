defmodule PrismaticWeb.Schemas.GlossaryTerm do
  @moduledoc """
  Glossary term schema with UI metadata for Learn integration.

  This schema provides the foundation for Academy content without creating
  a parallel system. It stores UI metadata that determines Learn button
  visibility and Labs integration options.

  ## Architecture Compliance

  - UI metadata only (no backend Learn logic)
  - Foundation for Academy content composition
  - Integration with existing platform storage
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: binary() | nil,
          slug: String.t(),
          title: String.t(),
          definition: String.t(),
          domain: String.t() | nil,
          complexity_level: String.t(),
          ui_config: map(),
          tags: list(String.t()),
          related_terms: list(String.t()),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "glossary_terms" do
    field(:slug, :string)
    field(:title, :string)
    field(:definition, :string)
    field(:domain, :string)
    field(:complexity_level, :string, default: "beginner")
    field(:ui_config, :map, default: %{})
    field(:tags, {:array, :string}, default: [])
    field(:related_terms, {:array, :string}, default: [])

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for glossary term creation and updates.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(glossary_term, attrs) do
    glossary_term
    |> cast(attrs, [
      :slug,
      :title,
      :definition,
      :domain,
      :complexity_level,
      :ui_config,
      :tags,
      :related_terms
    ])
    |> validate_required([:slug, :title, :definition])
    |> validate_length(:slug, min: 2, max: 100)
    |> validate_length(:title, min: 2, max: 200)
    |> validate_length(:definition, min: 10, max: 2000)
    |> validate_inclusion(:complexity_level, ~w(beginner intermediate advanced expert))
    |> validate_slug_format()
    |> validate_ui_config()
    |> unique_constraint(:slug, name: :glossary_terms_slug_index)
  end

  @doc """
  Seed data for MVP glossary terms with UI metadata.
  """
  @spec seed_data() :: [map()]
  def seed_data do
    [
      %{
        slug: "bifurcation",
        title: "Bifurcation",
        definition:
          "A sudden, dramatic change in system behavior when a parameter crosses a critical threshold. In Prismatic risk analysis, this appears when domain reputation scores shift categories rapidly.",
        domain: "risk_analysis",
        complexity_level: "intermediate",
        ui_config: %{
          "has_academy" => true,
          "has_labs" => true,
          "labs_api" => "risk/analyze",
          "difficulty" => "intermediate",
          "estimated_time" => "5-10min",
          "prerequisites" => ["risk_analysis", "scoring_algorithms"]
        },
        tags: ["risk", "analysis", "scoring", "thresholds"],
        related_terms: ["risk_scoring", "false_positive", "threshold", "drift"]
      },
      %{
        slug: "risk_scoring",
        title: "Risk Scoring",
        definition:
          "A quantitative assessment of potential threats or vulnerabilities using mathematical models and evidence-based criteria. Prismatic uses composite scoring algorithms with confidence intervals.",
        domain: "security_assessment",
        complexity_level: "intermediate",
        ui_config: %{
          "has_academy" => true,
          "has_labs" => true,
          "labs_api" => "perimeter/score",
          "difficulty" => "intermediate",
          "estimated_time" => "8-15min",
          "prerequisites" => ["security_assessment"]
        },
        tags: ["security", "scoring", "assessment", "quantitative"],
        related_terms: ["bifurcation", "security_assessment", "compliance"]
      },
      %{
        slug: "false_positive",
        title: "False Positive",
        definition:
          "An incorrect identification of a threat or anomaly where normal behavior is flagged as suspicious. In security contexts, this leads to alert fatigue and reduced effectiveness.",
        domain: "detection_engine",
        complexity_level: "beginner",
        ui_config: %{
          "has_academy" => true,
          "has_labs" => true,
          "labs_api" => "detection/analyze",
          "difficulty" => "beginner",
          "estimated_time" => "3-7min",
          "prerequisites" => []
        },
        tags: ["detection", "alerts", "accuracy", "tuning"],
        related_terms: ["bifurcation", "drift", "detection_tuning"]
      },
      %{
        slug: "drift",
        title: "Drift",
        definition:
          "Gradual degradation in system performance or accuracy over time due to changing conditions, data patterns, or environmental factors. Requires continuous monitoring and recalibration.",
        domain: "monitoring",
        complexity_level: "intermediate",
        ui_config: %{
          "has_academy" => true,
          "has_labs" => false,
          "difficulty" => "intermediate",
          "estimated_time" => "5-10min",
          "prerequisites" => ["monitoring", "statistical_analysis"]
        },
        tags: ["monitoring", "degradation", "performance", "calibration"],
        related_terms: ["bifurcation", "false_positive", "monitoring"]
      },
      %{
        slug: "threshold",
        title: "Threshold",
        definition:
          "A predefined boundary value that triggers system responses or state changes. Critical for balancing sensitivity vs. specificity in detection systems.",
        domain: "detection_engine",
        complexity_level: "beginner",
        ui_config: %{
          "has_academy" => true,
          "has_labs" => false,
          "difficulty" => "beginner",
          "estimated_time" => "3-5min",
          "prerequisites" => []
        },
        tags: ["configuration", "tuning", "detection", "boundaries"],
        related_terms: ["bifurcation", "false_positive", "detection_tuning"]
      }
    ]
  end

  # Validate slug format (lowercase, hyphens/underscores only)
  defp validate_slug_format(changeset) do
    validate_format(changeset, :slug, ~r/^[a-z0-9_-]+$/,
      message: "must contain only lowercase letters, numbers, hyphens, and underscores"
    )
  end

  # Validate UI config structure
  defp validate_ui_config(changeset) do
    case get_change(changeset, :ui_config) do
      nil ->
        changeset

      ui_config when is_map(ui_config) ->
        if valid_ui_config?(ui_config) do
          changeset
        else
          add_error(changeset, :ui_config, "invalid ui_config structure")
        end

      _ ->
        add_error(changeset, :ui_config, "must be a map")
    end
  end

  # Validate UI config structure
  defp valid_ui_config?(ui_config) when is_map(ui_config) do
    required_keys = ["has_academy"]

    optional_keys = [
      "has_labs",
      "labs_api",
      "difficulty",
      "estimated_time",
      "prerequisites"
    ]

    all_valid_keys = required_keys ++ optional_keys
    config_keys = Map.keys(ui_config)

    # Check required keys exist
    required_present? = Enum.all?(required_keys, &(&1 in config_keys))

    # Check no invalid keys
    valid_keys? = Enum.all?(config_keys, &(&1 in all_valid_keys))

    required_present? && valid_keys?
  end

  defp valid_ui_config?(_), do: false

  @doc """
  Check if term has Academy content available.
  """
  @spec has_academy_content?(t()) :: boolean()
  def has_academy_content?(%__MODULE__{ui_config: %{"has_academy" => true}}), do: true
  def has_academy_content?(_), do: false

  @doc """
  Check if term has Labs integration available.
  """
  @spec has_labs_content?(t()) :: boolean()
  def has_labs_content?(%__MODULE__{ui_config: %{"has_labs" => true}}), do: true
  def has_labs_content?(_), do: false

  @doc """
  Get Labs API endpoint for term if available.
  """
  @spec labs_api_endpoint(t()) :: String.t() | nil
  def labs_api_endpoint(%__MODULE__{ui_config: %{"labs_api" => api}}) when is_binary(api), do: api
  def labs_api_endpoint(_), do: nil

  @doc """
  Get complexity level for term.
  """
  @spec complexity_level(t()) :: String.t()
  def complexity_level(%__MODULE__{complexity_level: level}), do: level
end
