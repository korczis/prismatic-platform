defmodule AiDrift.Enterprise.PolicyVersion do
  @moduledoc """
  Policy Version Schema for AI Drift Enterprise System.

  Tracks versioned instances of policies with full configuration snapshots.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias AiDrift.Enterprise.Policy

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime]

  @type t :: %__MODULE__{
          id: binary(),
          policy_id: binary(),
          version: String.t(),
          cost_fp: float(),
          cost_fn: float(),
          profile: atom(),
          tests: [atom()],
          calibration_method: atom(),
          metadata: map(),
          active: boolean(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "policy_versions" do
    belongs_to(:policy, Policy)

    field(:version, :string)
    field(:cost_fp, :float)
    field(:cost_fn, :float)
    field(:profile, Ecto.Enum, values: [:conservative, :balanced, :aggressive])
    field(:tests, {:array, Ecto.Enum}, values: [:ks, :psi, :drift, :custom])
    field(:calibration_method, Ecto.Enum, values: [:platt, :isotonic, :bayesian])
    field(:metadata, :map, default: %{})
    field(:active, :boolean, default: false)

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for a policy version.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(%__MODULE__{} = policy_version, attrs) do
    policy_version
    |> cast(attrs, [
      :policy_id,
      :version,
      :cost_fp,
      :cost_fn,
      :profile,
      :tests,
      :calibration_method,
      :metadata,
      :active
    ])
    |> validate_required([
      :policy_id,
      :version,
      :cost_fp,
      :cost_fn,
      :profile,
      :tests,
      :calibration_method
    ])
    |> validate_number(:cost_fp, greater_than: 0)
    |> validate_number(:cost_fn, greater_than: 0)
    |> validate_length(:version, min: 1, max: 50)
    |> validate_format(:version, ~r/^\d+\.\d+\.\d+(-\w+)?$/, message: "must be valid semantic version")
    |> unique_constraint([:policy_id, :version])
    |> foreign_key_constraint(:policy_id)
  end

  @doc """
  Activates a specific policy version, deactivating all others for the same policy.
  """
  @spec activate(t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def activate(%__MODULE__{} = version) do
    # This would typically be implemented with a multi/transaction
    # For now, just return the version marked as active
    changeset(version, %{active: true})
  end
end
