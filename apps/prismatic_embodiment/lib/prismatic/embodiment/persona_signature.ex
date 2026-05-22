defmodule PrismaticEmbodiment.PersonaSignature do
  @moduledoc """
  Ecto schema for durable persona identity vectors.

  Represents 4-dimensional tonal identity (formality, warmth, directness, certainty_style)
  with worldview anchors and epistemic style metadata.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type status :: :active | :superseded | :quarantined
  @type language_mode :: :czech | :english | :bilingual
  @type t :: %__MODULE__{
          avatar_id: integer() | nil,
          formality: float(),
          warmth: float(),
          directness: float(),
          certainty_style: float(),
          status: status(),
          language_mode: language_mode(),
          version: String.t(),
          hedge_threshold: float(),
          dissent_required_above: float(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  schema "avatar_persona_signatures" do
    field(:avatar_id, :integer)
    field(:formality, :float)
    field(:warmth, :float)
    field(:directness, :float)
    field(:certainty_style, :float)
    field(:status, Ecto.Enum, values: [:active, :superseded, :quarantined], default: :active)
    field(:language_mode, Ecto.Enum, values: [:czech, :english, :bilingual], default: :czech)
    field(:version, :string)
    field(:hedge_threshold, :float, default: 0.3)
    field(:dissent_required_above, :float, default: 0.8)
    timestamps(type: :utc_datetime_usec)
  end

  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(persona, attrs) do
    persona
    |> cast(attrs, [
      :avatar_id,
      :formality,
      :warmth,
      :directness,
      :certainty_style,
      :status,
      :language_mode,
      :version,
      :hedge_threshold,
      :dissent_required_above
    ])
    |> validate_required([
      :formality,
      :warmth,
      :directness,
      :certainty_style,
      :version
    ])
    |> validate_number(:formality, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:warmth, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:directness, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:certainty_style,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> validate_format(:version, ~r/^\d+\.\d+\.\d+$/, message: "must be valid semver")
  end

  @spec default_czech() :: t()
  def default_czech do
    %__MODULE__{
      formality: 0.6,
      warmth: 0.7,
      directness: 0.8,
      certainty_style: 0.65,
      status: :active,
      language_mode: :czech,
      version: "0.1.0",
      hedge_threshold: 0.3,
      dissent_required_above: 0.8
    }
  end

  @spec tonal_vector(t()) :: [float()]
  def tonal_vector(persona) do
    [persona.formality, persona.warmth, persona.directness, persona.certainty_style]
  end
end
