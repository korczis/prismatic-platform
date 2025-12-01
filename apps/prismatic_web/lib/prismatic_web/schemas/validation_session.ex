defmodule PrismaticWeb.Schemas.ValidationSession do
  @moduledoc """
  Ecto schema for validation sessions.

  Validation sessions group related validation operations and provide
  a way to track complex validation workflows across multiple requests.
  """
  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.ValidationChain
  alias PrismaticWeb.Schemas.ValidationRequest

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @consciousness_levels ~w(l1_reaction l2_pattern l3_prediction l4_reflection l5_meta_reflection l6_abstraction l7_transposition l8_epistemic_resonance l9_self_recursive l10_trans_ontological l11_annihilation l12_singularity)a
  @validation_statuses ~w(pending queued running completed failed timeout cancelled)a

  schema "validation_sessions" do
    field(:session_name, :string)
    field(:description, :string)
    field(:consciousness_level, Ecto.Enum, values: @consciousness_levels, default: :l6_abstraction)
    field(:session_metadata, :map, default: %{})
    field(:status, Ecto.Enum, values: @validation_statuses, default: :pending)
    field(:created_by, :string)
    field(:started_at, :utc_datetime)
    field(:completed_at, :utc_datetime)
    field(:total_requests, :integer, default: 0)
    field(:completed_requests, :integer, default: 0)
    field(:failed_requests, :integer, default: 0)

    has_many(:validation_requests, ValidationRequest, foreign_key: :session_id)
    has_many(:validation_chains, ValidationChain, foreign_key: :session_id)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(session, attrs) do
    session
    |> cast(attrs, [
      :session_name,
      :description,
      :consciousness_level,
      :session_metadata,
      :status,
      :created_by,
      :started_at,
      :completed_at,
      :total_requests,
      :completed_requests,
      :failed_requests
    ])
    |> validate_required([:session_name, :consciousness_level, :status])
    |> validate_inclusion(:consciousness_level, @consciousness_levels)
    |> validate_inclusion(:status, @validation_statuses)
    |> validate_number(:total_requests, greater_than_or_equal_to: 0)
    |> validate_number(:completed_requests, greater_than_or_equal_to: 0)
    |> validate_number(:failed_requests, greater_than_or_equal_to: 0)
    |> validate_session_consistency()
  end

  @doc """
  Creates a changeset for a new validation session.
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    attrs_with_defaults =
      attrs
      |> Map.put_new("created_by", "system")
      |> Map.put_new("consciousness_level", "l6_abstraction")
      |> Map.put_new("status", "pending")

    changeset(%__MODULE__{}, attrs_with_defaults)
  end

  @doc """
  Updates session progress when requests are completed.
  """
  @spec update_progress_changeset(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_progress_changeset(session, completed_count, failed_count) do
    total_processed = completed_count + failed_count

    attrs = %{
      completed_requests: completed_count,
      failed_requests: failed_count,
      status: determine_session_status(session.total_requests, total_processed)
    }

    attrs =
      if attrs.status == :completed do
        Map.put(attrs, :completed_at, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second))
      else
        attrs
      end

    changeset(session, attrs)
  end

  @doc """
  Starts a validation session.
  """
  @spec start_session_changeset(term()) :: {:ok, pid()} | {:error, term()}
  def start_session_changeset(session) do
    changeset(session, %{
      status: :running,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })
  end

  @doc """
  Completes a validation session.
  """
  @spec complete_session_changeset(term(), term()) :: term()
  def complete_session_changeset(session, final_metadata \\ %{}) do
    updated_metadata = Map.merge(session.session_metadata || %{}, final_metadata)

    changeset(session, %{
      status: :completed,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      session_metadata: updated_metadata
    })
  end

  @doc """
  Fails a validation session with error information.
  """
  @spec fail_session_changeset(term(), term()) :: term()
  def fail_session_changeset(session, error_reason) do
    metadata = Map.put(session.session_metadata || %{}, :error, error_reason)

    changeset(session, %{
      status: :failed,
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      session_metadata: metadata
    })
  end

  # Private helper functions

  defp validate_session_consistency(changeset) do
    completed = get_field(changeset, :completed_requests) || 0
    failed = get_field(changeset, :failed_requests) || 0
    total = get_field(changeset, :total_requests) || 0

    if completed + failed > total do
      add_error(changeset, :completed_requests, "completed + failed requests cannot exceed total requests")
    else
      changeset
    end
  end

  defp determine_session_status(total_requests, processed_requests) do
    cond do
      processed_requests >= total_requests and total_requests > 0 -> :completed
      processed_requests > 0 -> :running
      true -> :pending
    end
  end
end
