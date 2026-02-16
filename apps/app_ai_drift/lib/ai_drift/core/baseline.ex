defmodule AppAiDrift.Core.Baseline do
  @moduledoc """
  Ecto schema for AI baselines.

  Baselines represent statistical profiles of normal behavior
  used as reference points for drift detection.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "ai_drift_baselines" do
    field(:system_id, :string)
    field(:tenant_id, :string)
    field(:version, :string)
    field(:computed_at, :utc_datetime_usec)
    field(:statistics, :map)
    field(:distribution, :map)
    field(:sample_size, :integer)
    field(:active, :boolean, default: true)
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [:system_id, :tenant_id, :version, :computed_at, :statistics, :sample_size]
  @optional_fields [:distribution, :active, :metadata]

  @doc """
  Creates a changeset for baseline validation.
  """
  def changeset(baseline, attrs) do
    baseline
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:sample_size, greater_than: 0)
    |> validate_statistics()
    |> unique_constraint(:version, name: :ai_drift_baselines_tenant_id_system_id_version_index)
  end

  defp validate_statistics(changeset) do
    validate_change(changeset, :statistics, fn :statistics, statistics ->
      # Only require mean and std for empirical distribution approach
      # min/max can be derived from distribution.values if needed
      required_keys = ["mean", "std"]

      missing_keys = required_keys -- Map.keys(statistics)

      if Enum.empty?(missing_keys) do
        []
      else
        [{:statistics, "must contain keys: #{Enum.join(missing_keys, ", ")}"}]
      end
    end)
  end
end
