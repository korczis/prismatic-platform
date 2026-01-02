defmodule PrismaticCore.Schema.ValidationResult do
  @moduledoc """
  Ecto schema for validation results.

  Stores results from validation agents (Prolog, Lean 4, Nabla Infinity)
  with comprehensive performance metrics and detailed analysis data.
  """
  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticCore.Schema.Lean4Validation
  alias PrismaticCore.Schema.NablaConfidenceScore
  alias PrismaticCore.Schema.PrologValidation
  alias PrismaticCore.Schema.ValidationRequest

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @validator_types ~w(prolog lean4 nabla_infinity orchestrator)a
  @result_statuses ~w(success failure partial inconclusive error)a

  schema "validation_results" do
    field(:validator_type, Ecto.Enum, values: @validator_types)
    field(:agent_id, :string)
    field(:result_data, :map)
    field(:status, Ecto.Enum, values: @result_statuses)
    field(:confidence_score, :decimal)
    field(:execution_time_ms, :integer)
    field(:memory_usage_mb, :decimal)
    field(:cpu_time_ms, :integer)
    field(:proof_steps, :map)
    field(:error_details, :map)
    field(:warnings, :map)
    field(:metadata, :map, default: %{})

    belongs_to(:request, ValidationRequest)
    has_one(:prolog_validation, PrologValidation, foreign_key: :result_id)
    has_one(:lean4_validation, Lean4Validation, foreign_key: :result_id)
    has_one(:nabla_confidence_score, NablaConfidenceScore, foreign_key: :result_id)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.ValidationResult.changeset(arg_1, %{})
    result

    iex> PrismaticCore.Schema.ValidationResult.changeset(arg_2, %{})
    result

    iex> PrismaticCore.Schema.ValidationResult.changeset(arg_3, %{})
    result
  """
  def changeset(result, attrs) do
    result
    |> cast(attrs, [
      :request_id,
      :validator_type,
      :agent_id,
      :result_data,
      :status,
      :confidence_score,
      :execution_time_ms,
      :memory_usage_mb,
      :cpu_time_ms,
      :proof_steps,
      :error_details,
      :warnings,
      :metadata
    ])
    |> validate_required([:validator_type, :agent_id, :result_data, :status, :execution_time_ms])
    |> validate_inclusion(:validator_type, @validator_types)
    |> validate_inclusion(:status, @result_statuses)
    |> validate_number(:confidence_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:execution_time_ms, greater_than_or_equal_to: 0)
    |> validate_number(:memory_usage_mb, greater_than_or_equal_to: 0)
    |> validate_number(:cpu_time_ms, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:request_id)
    |> validate_result_data_structure()
  end

  defp create_changeset(attrs) do
    attrs_with_defaults =
      attrs
      |> Map.put_new("metadata", %{})
      |> Map.put_new("status", "success")

    changeset(%__MODULE__{}, attrs_with_defaults)
  end

  @doc """
  Creates a changeset for a successful validation result.
  """
  def success_changeset(
        request_id,
        validator_type,
        agent_id,
        result_data,
        confidence_score,
        execution_time_ms,
        opts \\ []
      ) do
    attrs = %{
      request_id: request_id,
      validator_type: validator_type,
      agent_id: agent_id,
      result_data: result_data,
      status: :success,
      confidence_score: confidence_score,
      execution_time_ms: execution_time_ms,
      memory_usage_mb: Keyword.get(opts, :memory_usage_mb),
      cpu_time_ms: Keyword.get(opts, :cpu_time_ms),
      proof_steps: Keyword.get(opts, :proof_steps),
      metadata: Keyword.get(opts, :metadata, %{})
    }

    create_changeset(attrs)
  end

  @doc """
  Creates a changeset for a failed validation result.
  """
  @spec failure_changeset(term(), term(), term(), term(), term(), term()) :: term()
  @doc """
  Executes failure changeset.

    iex> PrismaticCore.Schema.ValidationResult.failure_changeset("id_1", "id_1", "id_1", arg_1, ~T[12:00:01], arg_1)
    result

    iex> PrismaticCore.Schema.ValidationResult.failure_changeset("id_2", "id_2", "id_2", arg_2, ~T[12:00:02], arg_2)
    result

    iex> PrismaticCore.Schema.ValidationResult.failure_changeset("id_3", "id_3", "id_3", arg_3, ~T[12:00:03], arg_3)
    result
  """
  def failure_changeset(request_id, validator_type, agent_id, error_details, execution_time_ms, opts \\ []) do
    attrs = %{
      request_id: request_id,
      validator_type: validator_type,
      agent_id: agent_id,
      result_data: %{error: error_details},
      status: :failure,
      execution_time_ms: execution_time_ms,
      error_details: error_details,
      warnings: Keyword.get(opts, :warnings),
      metadata: Keyword.get(opts, :metadata, %{})
    }
    create_changeset(attrs)
  end

  @doc """
  Creates a changeset for a partial validation result.
  """
  def partial_changeset(
        request_id,
        validator_type,
        agent_id,
        result_data,
        confidence_score,
        execution_time_ms,
        warnings,
        opts \\ []
      ) do
    attrs = %{
      request_id: request_id,
      validator_type: validator_type,
      agent_id: agent_id,
      result_data: result_data,
      status: :partial,
      confidence_score: confidence_score,
      execution_time_ms: execution_time_ms,
      warnings: warnings,
      metadata: Keyword.get(opts, :metadata, %{})
    }

    create_changeset(attrs)
  end

  # Private helper functions

  defp validate_result_data_structure(changeset) do
    case get_field(changeset, :result_data) do
      nil ->
        changeset

      result_data when is_map(result_data) ->
        validator_type = get_field(changeset, :validator_type)
        validate_result_for_type(changeset, result_data, validator_type)

      _ ->
        add_error(changeset, :result_data, "must be a valid map structure")
    end
  end

  defp validate_result_for_type(changeset, result_data, validator_type) do
    case validator_type do
      :prolog ->
        validate_prolog_result(changeset, result_data)

      :lean4 ->
        validate_lean4_result(changeset, result_data)

      :nabla_infinity ->
        validate_nabla_result(changeset, result_data)

      :orchestrator ->
        validate_orchestrator_result(changeset, result_data)

      _ ->
        changeset
    end
  end

  defp validate_prolog_result(changeset, result_data) do
    required_keys = ["logical_consistency"]
    missing_keys = required_keys -- Map.keys(result_data)

    if missing_keys == [] do
      changeset
    else
      add_error(changeset, :result_data, "missing required keys for Prolog result: #{Enum.join(missing_keys, ", ")}")
    end
  end

  defp validate_lean4_result(changeset, result_data) do
    required_keys = ["theorems_proven", "theorems_failed"]
    missing_keys = required_keys -- Map.keys(result_data)

    if missing_keys == [] do
      changeset
    else
      add_error(changeset, :result_data, "missing required keys for Lean 4 result: #{Enum.join(missing_keys, ", ")}")
    end
  end

  defp validate_nabla_result(changeset, result_data) do
    required_keys = ["overall_confidence"]
    missing_keys = required_keys -- Map.keys(result_data)

    if missing_keys == [] do
      changeset
    else
      add_error(
        changeset,
        :result_data,
        "missing required keys for Nabla Infinity result: #{Enum.join(missing_keys, ", ")}"
      )
    end
  end

  defp validate_orchestrator_result(changeset, result_data) do
    required_keys = ["combined_confidence", "validation_summary"]
    missing_keys = required_keys -- Map.keys(result_data)

    if missing_keys == [] do
      changeset
    else
      add_error(
        changeset,
        :result_data,
        "missing required keys for orchestrator result: #{Enum.join(missing_keys, ", ")}"
      )
    end
  end
end
