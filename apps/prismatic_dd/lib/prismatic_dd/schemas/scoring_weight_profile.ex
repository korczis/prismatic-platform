defmodule PrismaticDd.Schemas.ScoringWeightProfile do
  @moduledoc """
  Persisted snapshot of a scoring engine weight profile.

  Every time `PrismaticDd.Decision.WeightUpdater.apply_signals/3` produces
  a new weight set, a row is inserted here. The history of rows for a
  given `profile_name` is the adaptive learning trail — you can replay
  any past decision with the exact weights in force at that time, and
  you can see which reconciliation reports drove which adjustments.

  This schema is intentionally append-only. Weights are never updated
  in place; a new row is always inserted. The current active weights
  for a profile are the most recent row (ordered by `inserted_at`).

  ## Fields

    * `:profile_name` — stable identifier for a weight profile (e.g.
      `"default"`, `"financial_dd"`, `"executive_screen"`). Multiple
      profiles can coexist, each learning independently.

    * `:weights` — the dimension weights as a JSONB map. Always sums
      to 1.0. Keys are `"legal"`, `"financial"`, `"integrity"`,
      `"evidence"`.

    * `:source_reconciliation_id` — the reconciliation report that
      drove this update, or `nil` for the initial seed row.

    * `:learning_rate` — the learning rate that was applied. Stored
      for reproducibility of the transition.

    * `:changes` — array of per-dimension change records, each with
      `dimension`, `before`, `after`, `delta`, `reason`. Empty for
      seed rows.

    * `:reason` — human-readable summary of why this update was made.

  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "dd_scoring_weight_profiles" do
    field(:profile_name, :string)
    field(:weights, :map)
    field(:source_reconciliation_id, :binary_id)
    field(:learning_rate, :float)
    field(:changes, {:array, :map}, default: [])
    field(:reason, :string)

    timestamps(type: :utc_datetime_usec)
  end

  @required [:profile_name, :weights]
  @optional [:source_reconciliation_id, :learning_rate, :changes, :reason]

  @doc """
  Builds a changeset for inserting a new weight profile row.

  Validates that weights contains the four known dimensions and that
  they sum to 1.0 within a tight tolerance.
  """
  def changeset(profile, attrs) do
    profile
    |> cast(attrs, @required ++ @optional)
    |> validate_required(@required)
    |> validate_length(:profile_name, min: 1, max: 200)
    |> validate_weights_shape()
    |> validate_weights_sum()
  end

  defp validate_weights_shape(changeset) do
    case get_field(changeset, :weights) do
      nil ->
        changeset

      weights when is_map(weights) ->
        # Accept both string and atom keys. The atoms :legal, :financial,
        # :integrity, :evidence are already loaded because WeightUpdater
        # and ScoringEngine use them; using String.to_existing_atom keeps
        # the atom table safe against untrusted input.
        missing =
          ~w(legal financial integrity evidence)
          |> Enum.reject(fn k ->
            Map.has_key?(weights, k) or
              Map.has_key?(weights, safe_atom(k))
          end)

        if missing == [] do
          changeset
        else
          add_error(changeset, :weights, "missing dimensions: #{Enum.join(missing, ", ")}")
        end

      _ ->
        add_error(changeset, :weights, "must be a map")
    end
  end

  # Only the four known weight dimensions may be resolved to atoms here.
  # Any other input returns nil, which ends up flagged as a missing
  # dimension by validate_weights_shape rather than creating a new atom.
  defp safe_atom("legal"), do: :legal
  defp safe_atom("financial"), do: :financial
  defp safe_atom("integrity"), do: :integrity
  defp safe_atom("evidence"), do: :evidence
  defp safe_atom(_), do: nil

  defp validate_weights_sum(changeset) do
    case get_field(changeset, :weights) do
      weights when is_map(weights) ->
        total =
          weights
          |> Map.values()
          |> Enum.filter(&is_number/1)
          |> Enum.sum()

        if abs(total - 1.0) < 0.01 do
          changeset
        else
          add_error(
            changeset,
            :weights,
            "must sum to 1.0 (got #{Float.round(total * 1.0, 4)})"
          )
        end

      _ ->
        changeset
    end
  end
end
