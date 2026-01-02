defmodule PrismaticCore.Schema.Lean4Validation do
  @moduledoc """
  Ecto schema for Lean 4 specific validation data.

  Stores detailed Lean 4 theorem proving results including formal proofs,
  type checking, and proof strength analysis.
  """
  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticCore.Schema.ValidationResult

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "lean4_validations" do
    field(:theorems_attempted, :map)
    field(:mathlib_version, :string)
    field(:lean_version, :string)
    field(:theorems_proven, :integer, default: 0)
    field(:theorems_failed, :integer, default: 0)
    field(:formal_proofs, :map, default: %{})
    field(:type_errors, :map, default: %{})
    field(:proof_strength, :decimal)
    field(:tactic_applications, :integer, default: 0)
    field(:type_checking_time_ms, :integer, default: 0)
    field(:proof_search_time_ms, :integer, default: 0)

    belongs_to(:result, ValidationResult)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.Lean4Validation.changeset("id_1", %{})
    result

    iex> PrismaticCore.Schema.Lean4Validation.changeset("id_2", %{})
    result

    iex> PrismaticCore.Schema.Lean4Validation.changeset("id_3", %{})
    result
  """
  def changeset(lean4_validation, attrs) do
    lean4_validation
    |> cast(attrs, [
      :result_id,
      :theorems_attempted,
      :mathlib_version,
      :lean_version,
      :theorems_proven,
      :theorems_failed,
      :formal_proofs,
      :type_errors,
      :proof_strength,
      :tactic_applications,
      :type_checking_time_ms,
      :proof_search_time_ms
    ])
    |> validate_required([:theorems_attempted])
    |> validate_number(:theorems_proven, greater_than_or_equal_to: 0)
    |> validate_number(:theorems_failed, greater_than_or_equal_to: 0)
    |> validate_number(:proof_strength, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:tactic_applications, greater_than_or_equal_to: 0)
    |> validate_number(:type_checking_time_ms, greater_than_or_equal_to: 0)
    |> validate_number(:proof_search_time_ms, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:result_id)
    |> validate_lean4_data_structure()
  end

  @doc """
  Creates a changeset for a new Lean 4 validation.
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Creates changeset given attrs.

    iex> PrismaticCore.Schema.Lean4Validation.create_changeset(%{})
    {:ok, struct}

    iex> PrismaticCore.Schema.Lean4Validation.create_changeset(%{})
    {:ok, struct}

    iex> PrismaticCore.Schema.Lean4Validation.create_changeset(%{})
    {:ok, struct}
  """
  def create_changeset(attrs) do
    attrs_with_defaults =
      attrs
      |> Map.put_new("theorems_proven", 0)
      |> Map.put_new("theorems_failed", 0)
      |> Map.put_new("formal_proofs", %{})
      |> Map.put_new("type_errors", %{})
      |> Map.put_new("tactic_applications", 0)
      |> Map.put_new("type_checking_time_ms", 0)
      |> Map.put_new("proof_search_time_ms", 0)

    changeset(%__MODULE__{}, attrs_with_defaults)
  end

  @doc """
  Creates a changeset for successful Lean 4 validation.
  """
  @spec success_changeset(term(), term(), term(), term(), term()) :: term()
  @doc """
  Executes success changeset.

    iex> PrismaticCore.Schema.Lean4Validation.success_changeset("id_1", arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.Lean4Validation.success_changeset("id_2", arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.Lean4Validation.success_changeset("id_3", arg_3, arg_3, arg_3, arg_3)
    result
  """
  def success_changeset(result_id, theorems_attempted, theorems_proven, theorems_failed, opts \\ []) do
    attrs = %{
      result_id: result_id,
      theorems_attempted: theorems_attempted,
      theorems_proven: theorems_proven,
      theorems_failed: theorems_failed,
      mathlib_version: Keyword.get(opts, :mathlib_version),
      lean_version: Keyword.get(opts, :lean_version),
      formal_proofs: Keyword.get(opts, :formal_proofs, %{}),
      type_errors: Keyword.get(opts, :type_errors, %{}),
      proof_strength: Keyword.get(opts, :proof_strength),
      tactic_applications: Keyword.get(opts, :tactic_applications, 0),
      type_checking_time_ms: Keyword.get(opts, :type_checking_time_ms, 0),
      proof_search_time_ms: Keyword.get(opts, :proof_search_time_ms, 0)
    }

    create_changeset(attrs)
  end

  # Private helper functions

  defp validate_lean4_data_structure(changeset) do
    changeset
    |> validate_theorems_structure()
    |> validate_proof_consistency()
  end

  defp validate_theorems_structure(changeset) do
    case get_field(changeset, :theorems_attempted) do
      nil ->
        changeset

      theorems when is_map(theorems) ->
        if Map.has_key?(theorems, "theorems") and is_list(theorems["theorems"]) do
          changeset
        else
          add_error(changeset, :theorems_attempted, "must contain 'theorems' key with list of theorem statements")
        end

      _ ->
        add_error(changeset, :theorems_attempted, "must be a valid map structure")
    end
  end

  defp validate_proof_consistency(changeset) do
    proven = get_field(changeset, :theorems_proven) || 0
    failed = get_field(changeset, :theorems_failed) || 0

    case get_field(changeset, :theorems_attempted) do
      %{"theorems" => theorems} when is_list(theorems) ->
        total_attempted = length(theorems)

        if proven + failed > total_attempted do
          add_error(changeset, :theorems_proven, "proven + failed theorems cannot exceed total attempted")
        else
          changeset
        end

      _ ->
        changeset
    end
  end
end
