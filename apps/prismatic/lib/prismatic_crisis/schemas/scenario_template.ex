defmodule PrismaticCrisis.Schemas.ScenarioTemplate do
  @moduledoc """
  Schema for crisis scenario templates stored in PostgreSQL.

  Represents a reusable scenario template that defines the structure,
  content, and configuration for a crisis simulation exercise. Templates
  are the persistent, database-backed equivalent of the hardcoded scenario
  configurations in `PrismaticCrisis.ScenarioEngine`.

  ## Fields

  - `id` - UUID primary key
  - `slug` - Unique URL-safe identifier (e.g., "hostage-negotiation")
  - `name` - Human-readable scenario name
  - `category` - Scenario category (negotiation, emergency, psychological, etc.)
  - `scenario_type` - Atom-safe type identifier matching ScenarioEngine types
  - `difficulty` - Difficulty level (beginner, intermediate, advanced, expert)
  - `duration_minutes` - Estimated exercise duration
  - `total_steps` - Number of decision steps in the scenario
  - `time_limit_seconds` - Time limit for the entire exercise
  - `briefing` - Initial briefing text presented to the user
  - `objectives` - List of objective maps with descriptions
  - `rules` - List of rule maps governing scenario behavior
  - `steps` - Map of step number to step configuration (prompts, options)
  - `metadata` - Additional configuration and metadata
  - `glossary_terms` - Related glossary term slugs for cross-referencing
  - `academy_topics` - Related Academy topic slugs for learning integration
  - `lab_integrations` - Related lab exercise identifiers
  - `tags` - Freeform tags for filtering and categorization
  - `source_document` - Reference to source material or document
  - `is_active` - Whether the template is available for new exercises

  ## Associations

  - `has_many :exercises` - All exercises started from this template
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          slug: String.t(),
          name: String.t(),
          category: String.t(),
          scenario_type: String.t(),
          difficulty: String.t() | nil,
          duration_minutes: non_neg_integer() | nil,
          total_steps: pos_integer(),
          time_limit_seconds: non_neg_integer() | nil,
          briefing: String.t(),
          objectives: [map()] | nil,
          rules: [map()] | nil,
          steps: map(),
          metadata: map(),
          glossary_terms: [String.t()],
          academy_topics: [String.t()],
          lab_integrations: [String.t()],
          tags: [String.t()],
          source_document: String.t() | nil,
          is_active: boolean(),
          exercises: [PrismaticCrisis.Schemas.Exercise.t()] | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "crisis_scenario_templates" do
    field :slug, :string
    field :name, :string
    field :category, :string
    field :scenario_type, :string
    field :difficulty, :string
    field :duration_minutes, :integer
    field :total_steps, :integer
    field :time_limit_seconds, :integer
    field :briefing, :string
    field :objectives, {:array, :map}
    field :rules, {:array, :map}
    field :steps, :map
    field :metadata, :map, default: %{}
    field :glossary_terms, {:array, :string}, default: []
    field :academy_topics, {:array, :string}, default: []
    field :lab_integrations, {:array, :string}, default: []
    field :tags, {:array, :string}, default: []
    field :source_document, :string
    field :is_active, :boolean, default: true

    has_many :exercises, PrismaticCrisis.Schemas.Exercise, foreign_key: :template_id

    timestamps(type: :utc_datetime)
  end

  @required_fields [:slug, :name, :category, :scenario_type, :total_steps, :briefing, :steps]
  @optional_fields [
    :difficulty,
    :duration_minutes,
    :time_limit_seconds,
    :objectives,
    :rules,
    :metadata,
    :glossary_terms,
    :academy_topics,
    :lab_integrations,
    :tags,
    :source_document,
    :is_active
  ]

  @valid_categories ~w(negotiation emergency psychological training law_enforcement domestic community)
  @valid_difficulties ~w(beginner intermediate advanced expert)

  @doc """
  Creates a changeset for a ScenarioTemplate.

  ## Validations

  - `slug` - Required, unique
  - `name` - Required
  - `category` - Required, must be one of: #{Enum.join(@valid_categories, ", ")}
  - `scenario_type` - Required
  - `total_steps` - Required, must be > 0
  - `briefing` - Required
  - `steps` - Required
  - `difficulty` - Optional, must be one of: #{Enum.join(@valid_difficulties, ", ")}
  - `duration_minutes` - Optional, must be > 0
  - `time_limit_seconds` - Optional, must be > 0
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(template, attrs) do
    template
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> unique_constraint(:slug)
    |> validate_inclusion(:category, @valid_categories)
    |> validate_inclusion(:difficulty, @valid_difficulties)
    |> validate_number(:total_steps, greater_than: 0)
    |> validate_number(:duration_minutes, greater_than: 0)
    |> validate_number(:time_limit_seconds, greater_than: 0)
  end
end
