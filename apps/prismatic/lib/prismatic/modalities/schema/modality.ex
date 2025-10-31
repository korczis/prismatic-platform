defmodule Prismatic.Modalities.Schema.Modality do
  @moduledoc """
  Ecto schema for modality definitions.

  Modalities represent dynamic state variables that change over time and affect
  entity behavior. Unlike traits (which are relatively stable), modalities are
  fluid and represent current cognitive, emotional, physiological, or operational states.

  ## Modality Hierarchy (12 Layers)

  - **L1: Biological** - Physiological states (heart rate, breathing, sleep quality)
  - **L2: Affective** - Emotional states (joy, fear, anger, surprise)
  - **L3: Cognitive** - Thinking states (attention, memory, problem-solving mode)
  - **L4: Social** - Interpersonal states (rapport, empathy resonance, trust level)
  - **L5: Meta-cognitive** - Self-awareness states (introspection, metacognition)
  - **L6: Motivational** - Drive states (achievement, affiliation, power)
  - **L7: Attentional** - Focus states (selective attention, divided attention)
  - **L8: Temporal** - Time perception states (time pressure, urgency, flow)
  - **L9: Spatial** - Spatial awareness states (location, orientation, proximity)
  - **L10: Epistemic** - Knowledge states (certainty, confusion, curiosity)
  - **L11: Existential** - Existential states (purpose, meaning, significance)
  - **L12: Transcendent** - Peak states (flow, transcendence, unity)

  ## Data Types

  - **Scalar** - Single numeric value (0.0-1.0 or custom range)
  - **Vector** - Multi-dimensional array [x, y, z]
  - **Enum** - Discrete categorical values
  - **Boolean** - True/false states
  - **Complex** - Custom structured data (JSON)

  ## Decay Models

  - **exponential** - Exponential decay: `value * exp(-k*t)`
  - **linear** - Linear decay: `value - k*t`
  - **step** - Step function: drops to zero after threshold
  - **logistic** - Logistic decay: sigmoid curve
  - **none** - No automatic decay

  ## Fields

  - `slug` - Unique identifier (e.g., "focus_level", "heart_rate_variability")
  - `name` - Display name (e.g., "Focus Level", "Heart Rate Variability")
  - `layer` - Modality layer (L1-L12)
  - `dtype` - Data type (:scalar, :vector, :enum, :boolean, :complex)
  - `domain_spec` - Data type specification (min/max, dimensions, values, schema)
  - `default_value` - Default initial value
  - `decay_model` - Decay model type
  - `decay_params` - Decay parameters (rate, half_life, threshold, etc.)
  - `unit` - Measurement unit (optional, e.g., "bpm", "percentage", "seconds")
  - `metadata` - Additional metadata (tags, categories, related modalities)
  - `version` - Modality definition version
  - `active` - Whether modality is active (soft delete)
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          slug: String.t(),
          name: String.t(),
          layer: layer(),
          dtype: dtype(),
          domain_spec: map(),
          default_value: term(),
          decay_model: decay_model(),
          decay_params: map(),
          unit: String.t() | nil,
          metadata: map(),
          version: String.t(),
          active: boolean(),
          entity_modalities:
            [Prismatic.Modalities.Schema.EntityModality.t()]
            | Ecto.Association.NotLoaded.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @type layer ::
          :l1_biological
          | :l2_affective
          | :l3_cognitive
          | :l4_social
          | :l5_metacognitive
          | :l6_motivational
          | :l7_attentional
          | :l8_temporal
          | :l9_spatial
          | :l10_epistemic
          | :l11_existential
          | :l12_transcendent

  @type dtype :: :scalar | :vector | :enum | :boolean | :complex

  @type decay_model :: :exponential | :linear | :step | :logistic | :none

  @layers [
    :l1_biological,
    :l2_affective,
    :l3_cognitive,
    :l4_social,
    :l5_metacognitive,
    :l6_motivational,
    :l7_attentional,
    :l8_temporal,
    :l9_spatial,
    :l10_epistemic,
    :l11_existential,
    :l12_transcendent
  ]

  @dtypes [:scalar, :vector, :enum, :boolean, :complex]
  @decay_models [:exponential, :linear, :step, :logistic, :none]

  schema "modalities" do
    field :slug, :string
    field :name, :string
    field :layer, Ecto.Enum, values: @layers
    field :dtype, Ecto.Enum, values: @dtypes
    field :domain_spec, :map
    field :default_value, :map
    field :decay_model, Ecto.Enum, values: @decay_models
    field :decay_params, :map, default: %{}
    field :unit, :string
    field :metadata, :map, default: %{}
    field :version, :string, default: "1.0.0"
    field :active, :boolean, default: true

    has_many :entity_modalities, Prismatic.Modalities.Schema.EntityModality,
      foreign_key: :modality_id

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating or updating modality definitions.

  ## Required Fields
  - slug
  - name
  - layer
  - dtype
  - domain_spec

  ## Validations
  - slug: unique, lowercase, underscore-separated
  - name: non-empty string
  - layer: one of #{inspect(@layers)}
  - dtype: one of #{inspect(@dtypes)}
  - decay_model: one of #{inspect(@decay_models)}
  - domain_spec: valid structure for dtype
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(modality, attrs) do
    modality
    |> cast(attrs, [
      :slug,
      :name,
      :layer,
      :dtype,
      :domain_spec,
      :default_value,
      :decay_model,
      :decay_params,
      :unit,
      :metadata,
      :version,
      :active
    ])
    |> validate_required([:slug, :name, :layer, :dtype, :domain_spec])
    |> validate_format(:slug, ~r/^[a-z][a-z0-9_]*$/,
      message: "must be lowercase with underscores"
    )
    |> validate_length(:name, min: 1, max: 100)
    |> validate_length(:unit, max: 50)
    |> validate_inclusion(:layer, @layers)
    |> validate_inclusion(:dtype, @dtypes)
    |> validate_inclusion(:decay_model, @decay_models)
    |> validate_domain_spec()
    |> validate_default_value()
    |> validate_decay_params()
    |> unique_constraint(:slug)
  end

  @doc """
  Validates domain_spec structure based on dtype.

  ## Scalar domain_spec
  - min: number
  - max: number
  - step: number (optional)
  - default: number

  ## Vector domain_spec
  - dimensions: positive integer
  - min: number (optional, applies to all dimensions)
  - max: number (optional, applies to all dimensions)
  - default: array of numbers

  ## Enum domain_spec
  - values: list of strings
  - default: string (must be in values list)

  ## Boolean domain_spec
  - default: boolean

  ## Complex domain_spec
  - schema: map describing structure
  - default: map matching schema
  """
  @spec validate_domain_spec(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  def validate_domain_spec(changeset) do
    dtype = get_field(changeset, :dtype)
    domain_spec = get_field(changeset, :domain_spec)

    case {dtype, domain_spec} do
      {nil, _} ->
        changeset

      {_, nil} ->
        add_error(changeset, :domain_spec, "is required")

      {:scalar, spec} when is_map(spec) ->
        validate_scalar_domain_spec(changeset, spec)

      {:vector, spec} when is_map(spec) ->
        validate_vector_domain_spec(changeset, spec)

      {:enum, spec} when is_map(spec) ->
        validate_enum_domain_spec(changeset, spec)

      {:boolean, spec} when is_map(spec) ->
        validate_boolean_domain_spec(changeset, spec)

      {:complex, spec} when is_map(spec) ->
        validate_complex_domain_spec(changeset, spec)

      {_, _} ->
        add_error(changeset, :domain_spec, "must be a map")
    end
  end

  defp validate_scalar_domain_spec(changeset, spec) do
    min = get_spec_value(spec, :min)
    max = get_spec_value(spec, :max)

    cond do
      is_nil(min) ->
        add_error(changeset, :domain_spec, "scalar must have min value")

      is_nil(max) ->
        add_error(changeset, :domain_spec, "scalar must have max value")

      min >= max ->
        add_error(changeset, :domain_spec, "min must be less than max")

      true ->
        changeset
    end
  end

  defp validate_vector_domain_spec(changeset, spec) do
    dimensions = get_spec_value(spec, :dimensions)

    if is_nil(dimensions) or not is_integer(dimensions) or dimensions < 1 do
      add_error(changeset, :domain_spec, "vector must have positive integer dimensions")
    else
      changeset
    end
  end

  defp validate_enum_domain_spec(changeset, spec) do
    values = get_spec_value(spec, :values)

    cond do
      is_nil(values) ->
        add_error(changeset, :domain_spec, "enum must have values list")

      not is_list(values) ->
        add_error(changeset, :domain_spec, "enum values must be a list")

      Enum.empty?(values) ->
        add_error(changeset, :domain_spec, "enum values cannot be empty")

      true ->
        changeset
    end
  end

  defp validate_boolean_domain_spec(changeset, _spec) do
    # Boolean domain_spec is simple, just needs default
    changeset
  end

  defp validate_complex_domain_spec(changeset, spec) do
    schema = get_spec_value(spec, :schema)

    if is_nil(schema) or not is_map(schema) do
      add_error(changeset, :domain_spec, "complex must have schema map")
    else
      changeset
    end
  end

  defp get_spec_value(spec, key) do
    Map.get(spec, to_string(key)) || Map.get(spec, key)
  end

  @doc """
  Validates default_value matches domain_spec.
  """
  @spec validate_default_value(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  def validate_default_value(changeset) do
    dtype = get_field(changeset, :dtype)
    domain_spec = get_field(changeset, :domain_spec)
    default_value = get_field(changeset, :default_value)

    # If default_value not provided, generate from domain_spec
    if is_nil(default_value) and not is_nil(domain_spec) do
      generated_default = generate_default_value(dtype, domain_spec)
      put_change(changeset, :default_value, generated_default)
    else
      changeset
    end
  end

  defp generate_default_value(:scalar, spec) do
    default = get_spec_value(spec, :default)
    if default, do: %{value: default}, else: %{value: 0.5}
  end

  defp generate_default_value(:vector, spec) do
    default = get_spec_value(spec, :default)
    dimensions = get_spec_value(spec, :dimensions) || 3

    value =
      if default && is_list(default) do
        default
      else
        List.duplicate(0.0, dimensions)
      end

    %{value: value}
  end

  defp generate_default_value(:enum, spec) do
    default = get_spec_value(spec, :default)
    values = get_spec_value(spec, :values) || []

    value =
      if default && default in values do
        default
      else
        List.first(values)
      end

    %{value: value}
  end

  defp generate_default_value(:boolean, spec) do
    default = get_spec_value(spec, :default)
    %{value: if(is_boolean(default), do: default, else: false)}
  end

  defp generate_default_value(:complex, spec) do
    default = get_spec_value(spec, :default)
    %{value: default || %{}}
  end

  @doc """
  Validates decay_params match decay_model.

  ## Exponential params
  - rate: decay rate (k in exp(-k*t))
  - half_life: alternative to rate (t½)

  ## Linear params
  - rate: decay rate per time unit

  ## Step params
  - threshold: time threshold for drop to zero

  ## Logistic params
  - rate: decay rate
  - midpoint: time at midpoint of decay
  """
  @spec validate_decay_params(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  def validate_decay_params(changeset) do
    decay_model = get_field(changeset, :decay_model)
    decay_params = get_field(changeset, :decay_params) || %{}

    case decay_model do
      :exponential ->
        validate_exponential_params(changeset, decay_params)

      :linear ->
        validate_linear_params(changeset, decay_params)

      :step ->
        validate_step_params(changeset, decay_params)

      :logistic ->
        validate_logistic_params(changeset, decay_params)

      :none ->
        changeset

      _ ->
        changeset
    end
  end

  defp validate_exponential_params(changeset, params) do
    rate = get_spec_value(params, :rate)
    half_life = get_spec_value(params, :half_life)

    if is_nil(rate) and is_nil(half_life) do
      add_error(changeset, :decay_params, "exponential decay requires rate or half_life")
    else
      changeset
    end
  end

  defp validate_linear_params(changeset, params) do
    rate = get_spec_value(params, :rate)

    if is_nil(rate) do
      add_error(changeset, :decay_params, "linear decay requires rate")
    else
      changeset
    end
  end

  defp validate_step_params(changeset, params) do
    threshold = get_spec_value(params, :threshold)

    if is_nil(threshold) do
      add_error(changeset, :decay_params, "step decay requires threshold")
    else
      changeset
    end
  end

  defp validate_logistic_params(changeset, params) do
    rate = get_spec_value(params, :rate)
    midpoint = get_spec_value(params, :midpoint)

    cond do
      is_nil(rate) ->
        add_error(changeset, :decay_params, "logistic decay requires rate")

      is_nil(midpoint) ->
        add_error(changeset, :decay_params, "logistic decay requires midpoint")

      true ->
        changeset
    end
  end

  @doc """
  Returns all available modality layers.
  """
  @spec layers() :: [layer()]
  def layers, do: @layers

  @doc """
  Returns all available data types.
  """
  @spec dtypes() :: [dtype()]
  def dtypes, do: @dtypes

  @doc """
  Returns all available decay models.
  """
  @spec decay_models() :: [decay_model()]
  def decay_models, do: @decay_models
end
