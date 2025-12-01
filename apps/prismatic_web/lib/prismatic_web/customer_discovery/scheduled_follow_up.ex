defmodule PrismaticWeb.CustomerDiscovery.ScheduledFollowUp do
  @moduledoc """
  Ecto schema for scheduled follow-ups in customer discovery.

  Manages automated follow-up scheduling, execution tracking, and
  cancellation logic for prospect engagement sequences.

  PLAT-3032: Automated follow-up scheduling system.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.CustomerDiscovery.Prospect

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  # Valid values for schema fields
  @valid_sequence_types [
    "initial_outreach",
    "interview_reminder",
    "interview_follow_up",
    "response_follow_up",
    "no_response_follow_up",
    "positive_response",
    "interested_response"
  ]

  @valid_follow_up_types ["email", "linkedin", "phone", "sms"]
  @valid_statuses ["pending", "executed", "cancelled", "failed"]

  schema "scheduled_follow_ups" do
    # Foreign key relationship
    belongs_to(:prospect, Prospect)

    # Follow-up sequence information
    field(:sequence_type, :string)
    field(:step_number, :integer)

    # Scheduling information
    field(:scheduled_at, :utc_datetime)
    field(:follow_up_type, :string)
    field(:template_id, :string)

    # Execution tracking
    field(:status, :string, default: "pending")
    field(:executed_at, :utc_datetime)
    field(:execution_result, :map)
    field(:cancelled_reason, :string)
    field(:cancelled_at, :utc_datetime)

    # Retry tracking
    field(:retry_count, :integer, default: 0)
    field(:max_retries, :integer, default: 3)
    field(:last_error, :string)

    timestamps(type: :utc_datetime)
  end

  @doc """
  Returns the list of valid sequence type values.
  """
  def valid_sequence_types, do: @valid_sequence_types

  @doc """
  Returns the list of valid follow-up type values.
  """
  def valid_follow_up_types, do: @valid_follow_up_types

  @doc """
  Returns the list of valid status values.
  """
  def valid_statuses, do: @valid_statuses

  @doc """
  Changeset for creating a new scheduled follow-up.

  ## Required Fields
  - prospect_id
  - sequence_type
  - step_number
  - scheduled_at
  - follow_up_type
  - template_id

  ## Optional Fields
  - max_retries (default: 3)
  - execution_result
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [
      :prospect_id,
      :sequence_type,
      :step_number,
      :scheduled_at,
      :follow_up_type,
      :template_id,
      :max_retries
    ])
    |> validate_required([
      :prospect_id,
      :sequence_type,
      :step_number,
      :scheduled_at,
      :follow_up_type,
      :template_id
    ])
    |> validate_sequence_type()
    |> validate_follow_up_type()
    |> validate_step_number()
    |> validate_scheduled_at()
    |> validate_max_retries()
    |> foreign_key_constraint(:prospect_id)
  end

  @doc """
  Changeset for marking a follow-up as executed.

  Records execution timestamp and result details.
  """
  @spec execute_changeset(term(), term()) :: term()
  def execute_changeset(follow_up, execution_result) do
    follow_up
    |> cast(%{}, [])
    |> put_change(:status, "executed")
    |> put_change(:executed_at, DateTime.truncate(DateTime.utc_now(), :second))
    |> put_change(:execution_result, execution_result)
    |> validate_status()
  end

  @doc """
  Changeset for marking a follow-up as failed.

  Records failure reason and increments retry count.
  """
  @spec fail_changeset(term(), term()) :: term()
  def fail_changeset(follow_up, error_message) do
    new_retry_count = follow_up.retry_count + 1

    new_status =
      if new_retry_count >= follow_up.max_retries do
        "failed"
      else
        "pending"
      end

    follow_up
    |> cast(%{}, [])
    |> put_change(:status, new_status)
    |> put_change(:retry_count, new_retry_count)
    |> put_change(:last_error, error_message)
    |> validate_status()
  end

  @doc """
  Changeset for cancelling a follow-up.

  Records cancellation reason and timestamp.
  """
  @spec cancel_changeset(term(), term()) :: term()
  def cancel_changeset(follow_up, reason) do
    follow_up
    |> cast(%{}, [])
    |> put_change(:status, "cancelled")
    |> put_change(:cancelled_reason, reason)
    |> put_change(:cancelled_at, DateTime.truncate(DateTime.utc_now(), :second))
    |> validate_status()
  end

  @doc """
  Changeset for rescheduling a follow-up.

  Updates scheduled_at timestamp, resets retry count, and sets status to pending.
  """
  @spec reschedule_changeset(term(), term()) :: term()
  def reschedule_changeset(follow_up, new_scheduled_at) do
    follow_up
    |> cast(%{}, [])
    |> put_change(:scheduled_at, new_scheduled_at)
    |> put_change(:status, "pending")
    |> put_change(:retry_count, 0)
    |> put_change(:last_error, nil)
    |> validate_scheduled_at()
    |> validate_status()
  end

  # Private validation functions

  defp validate_sequence_type(changeset) do
    validate_inclusion(changeset, :sequence_type, @valid_sequence_types)
  end

  defp validate_follow_up_type(changeset) do
    validate_inclusion(changeset, :follow_up_type, @valid_follow_up_types)
  end

  defp validate_status(changeset) do
    validate_inclusion(changeset, :status, @valid_statuses)
  end

  defp validate_step_number(changeset) do
    validate_number(changeset, :step_number, greater_than: 0)
  end

  defp validate_scheduled_at(changeset) do
    case get_field(changeset, :scheduled_at) do
      nil ->
        changeset

      scheduled_at ->
        if DateTime.before?(scheduled_at, DateTime.truncate(DateTime.utc_now(), :second)) do
          add_error(changeset, :scheduled_at, "cannot be in the past")
        else
          changeset
        end
    end
  end

  defp validate_max_retries(changeset) do
    validate_number(changeset, :max_retries, greater_than_or_equal_to: 0, less_than_or_equal_to: 10)
  end
end
