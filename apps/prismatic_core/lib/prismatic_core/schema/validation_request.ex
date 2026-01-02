defmodule PrismaticCore.Schema.ValidationRequest do
  @moduledoc """
  Ecto schema for validation requests.

  Validation requests track individual validation operations with investigation context,
  supporting the tri-modal validation system (Prolog + Lean 4 + Nabla Infinity).
  """
  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticCore.Schema.Investigation
  alias PrismaticCore.Schema.ValidationAuditLog
  alias PrismaticCore.Schema.ValidationResult
  alias PrismaticCore.Schema.ValidationSession

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @request_types ~w(logical_consistency formal_proof epistemic_analysis comprehensive custom)a
  @validation_statuses ~w(pending queued running completed failed timeout cancelled)a
  @consciousness_levels ~w(l1_reaction l2_pattern l3_prediction l4_reflection l5_meta_reflection l6_abstraction l7_transposition l8_epistemic_resonance l9_self_recursive l10_trans_ontological l11_annihilation l12_singularity)a

  schema "validation_requests" do
    field(:request_type, Ecto.Enum, values: @request_types)
    field(:input_data, :map)
    field(:priority, :integer, default: 5)
    field(:status, Ecto.Enum, values: @validation_statuses, default: :pending)
    field(:timeout_ms, :integer, default: 300_000)
    field(:consciousness_level, Ecto.Enum, values: @consciousness_levels, default: :l6_abstraction)
    field(:validation_requirements, :map, default: %{})
    field(:created_by, :string)
    field(:started_at, :utc_datetime)
    field(:completed_at, :utc_datetime)
    field(:error_message, :string)
    field(:metadata, :map, default: %{})

    belongs_to(:investigation, Investigation)
    belongs_to(:session, ValidationSession)
    has_many(:validation_results, ValidationResult, foreign_key: :request_id)
    has_many(:audit_logs, ValidationAuditLog, foreign_key: :request_id)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.ValidationRequest.changeset(arg_1, %{})
    result

    iex> PrismaticCore.Schema.ValidationRequest.changeset(arg_2, %{})
    result

    iex> PrismaticCore.Schema.ValidationRequest.changeset(arg_3, %{})
    result
  """
  def changeset(request, attrs) do
    request
    |> cast(attrs, [
      :investigation_id,
      :session_id,
      :request_type,
      :input_data,
      :priority,
      :status,
      :timeout_ms,
      :consciousness_level,
      :validation_requirements,
      :created_by,
      :started_at,
      :completed_at,
      :error_message,
      :metadata
    ])
    |> validate_required([:request_type, :input_data, :consciousness_level])
    |> validate_inclusion(:request_type, @request_types)
    |> validate_inclusion(:status, @validation_statuses)
    |> validate_inclusion(:consciousness_level, @consciousness_levels)
    |> validate_number(:priority, greater_than_or_equal_to: 1, less_than_or_equal_to: 10)
    |> validate_number(:timeout_ms, greater_than: 0)
    |> foreign_key_constraint(:investigation_id)
    |> foreign_key_constraint(:session_id)
    |> validate_input_data_structure()
  end

  @doc """
  Creates a changeset for a new validation request.
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Creates changeset given attrs.

    iex> PrismaticCore.Schema.ValidationRequest.create_changeset(%{})
    {:ok, struct}

    iex> PrismaticCore.Schema.ValidationRequest.create_changeset(%{})
    {:ok, struct}

    iex> PrismaticCore.Schema.ValidationRequest.create_changeset(%{})
    {:ok, struct}
  """
  def create_changeset(attrs) do
    attrs_with_defaults =
      attrs
      |> Map.put_new("created_by", "system")
      |> Map.put_new("consciousness_level", "l6_abstraction")
      |> Map.put_new("status", "pending")
      |> Map.put_new("priority", 5)
      |> Map.put_new("timeout_ms", 300_000)

    changeset(%__MODULE__{}, attrs_with_defaults)
  end

  @doc """
  Starts a validation request.
  """
  @spec start_request_changeset(term()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts request changeset given request.

    iex> PrismaticCore.Schema.ValidationRequest.start_request_changeset(arg_1)
    result

    iex> PrismaticCore.Schema.ValidationRequest.start_request_changeset(arg_2)
    result

    iex> PrismaticCore.Schema.ValidationRequest.start_request_changeset(arg_3)
    result
  """
  def start_request_changeset(request) do
    changeset(request, %{
      status: :running,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  @doc """
  Completes a validation request.
  """
  @spec complete_request_changeset(term(), term()) :: term()
  @doc """
  Executes complete request changeset.

    iex> PrismaticCore.Schema.ValidationRequest.complete_request_changeset(arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.ValidationRequest.complete_request_changeset(arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.ValidationRequest.complete_request_changeset(arg_3, arg_3)
    result
  """
  def complete_request_changeset(request, final_metadata \\ %{}) do
    updated_metadata = Map.merge(request.metadata || %{}, final_metadata)

    changeset(request, %{
      status: :completed,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: updated_metadata
    })
  end

  @doc """
  Fails a validation request with error information.
  """
  @spec fail_request_changeset(term(), term()) :: term()
  @doc """
  Executes fail request changeset.

    iex> PrismaticCore.Schema.ValidationRequest.fail_request_changeset(arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.ValidationRequest.fail_request_changeset(arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.ValidationRequest.fail_request_changeset(arg_3, arg_3)
    result
  """
  def fail_request_changeset(request, error_reason) do
    changeset(request, %{
      status: :failed,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      error_message: error_reason
    })
  end

  @doc """
  Cancels a validation request.
  """
  @spec cancel_request_changeset(term(), term()) :: term()
  @doc """
  Executes cancel request changeset.

    iex> PrismaticCore.Schema.ValidationRequest.cancel_request_changeset(arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.ValidationRequest.cancel_request_changeset(arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.ValidationRequest.cancel_request_changeset(arg_3, arg_3)
    result
  """
  def cancel_request_changeset(request, reason \\ nil) do
    metadata =
      if reason do
        Map.put(request.metadata || %{}, :cancellation_reason, reason)
      else
        request.metadata
      end

    changeset(request, %{
      status: :cancelled,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: metadata
    })
  end

  @doc """
  Updates request priority.
  """
  @spec update_priority_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Updates priority changeset given request and given new priority.

    iex> PrismaticCore.Schema.ValidationRequest.update_priority_changeset(arg_1, arg_1)
    {:ok, updated}

    iex> PrismaticCore.Schema.ValidationRequest.update_priority_changeset(arg_2, arg_2)
    {:ok, updated}

    iex> PrismaticCore.Schema.ValidationRequest.update_priority_changeset(arg_3, arg_3)
    {:ok, updated}
  """
  def update_priority_changeset(request, new_priority) do
    changeset(request, %{priority: new_priority})
  end

  # Private helper functions

  defp validate_input_data_structure(changeset) do
    case get_field(changeset, :input_data) do
      nil ->
        changeset

      input_data when is_map(input_data) ->
        request_type = get_field(changeset, :request_type)
        validate_input_for_type(changeset, input_data, request_type)

      _ ->
        add_error(changeset, :input_data, "must be a valid map structure")
    end
  end

  defp validate_input_for_type(changeset, input_data, request_type) do
    case request_type do
      :logical_consistency ->
        validate_prolog_input(changeset, input_data)

      :formal_proof ->
        validate_lean4_input(changeset, input_data)

      :epistemic_analysis ->
        validate_nabla_input(changeset, input_data)

      :comprehensive ->
        validate_comprehensive_input(changeset, input_data)

      _ ->
        changeset
    end
  end

  defp validate_prolog_input(changeset, input_data) do
    required_keys = ["facts", "rules"]
    missing_keys = required_keys -- Map.keys(input_data)

    if missing_keys == [] do
      changeset
    else
      add_error(changeset, :input_data, "missing required keys for Prolog validation: #{Enum.join(missing_keys, ", ")}")
    end
  end

  defp validate_lean4_input(changeset, input_data) do
    required_keys = ["theorems"]
    missing_keys = required_keys -- Map.keys(input_data)

    if missing_keys == [] do
      changeset
    else
      add_error(changeset, :input_data, "missing required keys for Lean 4 validation: #{Enum.join(missing_keys, ", ")}")
    end
  end

  defp validate_nabla_input(changeset, input_data) do
    required_keys = ["evidence"]
    missing_keys = required_keys -- Map.keys(input_data)

    if missing_keys == [] do
      changeset
    else
      add_error(
        changeset,
        :input_data,
        "missing required keys for Nabla Infinity validation: #{Enum.join(missing_keys, ", ")}"
      )
    end
  end

  defp validate_comprehensive_input(changeset, input_data) do
    # For comprehensive validation, we need at least one of the validation types
    has_prolog = Map.has_key?(input_data, "facts") or Map.has_key?(input_data, "rules")
    has_lean4 = Map.has_key?(input_data, "theorems")
    has_nabla = Map.has_key?(input_data, "evidence")

    if has_prolog or has_lean4 or has_nabla do
      changeset
    else
      add_error(
        changeset,
        :input_data,
        "comprehensive validation requires at least one validation type (facts/rules, theorems, or evidence)"
      )
    end
  end
end
