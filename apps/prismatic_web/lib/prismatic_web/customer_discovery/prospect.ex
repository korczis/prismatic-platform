defmodule PrismaticWeb.CustomerDiscovery.Prospect do
  @moduledoc """
  Ecto schema for customer discovery prospects.

  Manages prospect information, outreach tracking, interview scheduling, and
  response tracking for customer discovery efforts.

  PLAT-3029: Complete Ecto schema implementation with database persistence.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  # Valid values for segment and status fields
  @valid_segments [
    "law_enforcement",
    "legal_professionals",
    "journalists",
    "investigators",
    "compliance_officers",
    "risk_analysts",
    "other"
  ]

  @valid_statuses [
    "new",
    "contacted",
    "responded",
    "scheduled",
    "interviewed",
    "converted",
    "declined",
    "inactive"
  ]

  @valid_response_types [
    "positive",
    "neutral",
    "negative",
    "interested",
    "not_interested",
    "need_more_info"
  ]

  schema "prospects" do
    # Basic information
    field(:name, :string)
    field(:company, :string)
    field(:email, :string)
    field(:linkedin_url, :string)
    field(:segment, :string)
    field(:status, :string, default: "new")
    field(:notes, :string, default: "")

    # Outreach tracking
    field(:outreach_template, :string)
    field(:outreach_sent_at, :utc_datetime)
    field(:last_contact, :utc_datetime)

    # Interview scheduling
    field(:interview_scheduled_at, :utc_datetime)
    field(:interview_duration, :integer)
    field(:interview_notes, :string)

    # Response tracking
    field(:response_type, :string)
    field(:response_received_at, :utc_datetime)

    # Soft delete support
    field(:deleted_at, :utc_datetime)

    timestamps(type: :utc_datetime)
  end

  @doc """
  Returns the list of valid segment values.
  """
  def valid_segments, do: @valid_segments

  @doc """
  Returns the list of valid status values.
  """
  def valid_statuses, do: @valid_statuses

  @doc """
  Returns the list of valid response types.
  """
  def valid_response_types, do: @valid_response_types

  @doc """
  Changeset for creating a new prospect.

  ## Required Fields
  - name
  - email
  - segment

  ## Optional Fields
  - company
  - linkedin_url
  - notes

  ## Validations
  - Email must be valid format
  - Segment must be one of valid_segments/0
  - Status defaults to "new"
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [
      :name,
      :company,
      :email,
      :linkedin_url,
      :segment,
      :notes
    ])
    |> validate_required([:name, :email, :segment])
    |> validate_email()
    |> validate_segment()
    |> validate_linkedin_url()
    |> unique_constraint(:email)
  end

  @doc """
  Changeset for updating prospect information.

  Allows updating most fields, enforces validation rules.
  """
  @spec update_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_changeset(prospect, attrs) do
    prospect
    |> cast(attrs, [
      :name,
      :company,
      :email,
      :linkedin_url,
      :segment,
      :status,
      :notes,
      :outreach_template,
      :outreach_sent_at,
      :last_contact,
      :interview_scheduled_at,
      :interview_duration,
      :interview_notes,
      :response_type,
      :response_received_at
    ])
    |> validate_email()
    |> validate_segment()
    |> validate_status()
    |> validate_response_type()
    |> validate_linkedin_url()
    |> validate_interview_duration()
    |> unique_constraint(:email)
  end

  @doc """
  Changeset for marking outreach sent.

  Sets status to "contacted", records template and timestamp.
  """
  @spec outreach_sent_changeset(term(), term()) :: term()
  def outreach_sent_changeset(prospect, template_id) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    prospect
    |> cast(%{}, [])
    |> put_change(:status, "contacted")
    |> put_change(:outreach_template, template_id)
    |> put_change(:outreach_sent_at, now)
    |> put_change(:last_contact, now)
    |> validate_status()
  end

  @doc """
  Changeset for scheduling an interview.

  Sets status to "scheduled", records interview details.
  """
  @spec schedule_interview_changeset(term(), term()) :: term()
  def schedule_interview_changeset(prospect, params) do
    prospect
    |> cast(params, [:interview_scheduled_at, :interview_duration, :interview_notes])
    |> put_change(:status, "scheduled")
    |> validate_required([:interview_scheduled_at, :interview_duration])
    |> validate_interview_duration()
    |> validate_status()
  end

  @doc """
  Changeset for marking a response received.

  Sets status to "responded", records response type and timestamp.
  """
  @spec response_received_changeset(term(), term()) :: term()
  def response_received_changeset(prospect, response_type) do
    prospect
    |> cast(%{}, [])
    |> put_change(:status, "responded")
    |> put_change(:response_type, response_type)
    |> put_change(:response_received_at, DateTime.truncate(DateTime.utc_now(), :second))
    |> validate_response_type()
    |> validate_status()
  end

  @doc """
  Changeset for soft deleting a prospect.

  Sets deleted_at timestamp without removing from database.
  """
  @spec soft_delete_changeset(term()) :: term()
  def soft_delete_changeset(prospect) do
    prospect
    |> cast(%{}, [])
    |> put_change(:deleted_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  # Private validation functions

  defp validate_email(changeset) do
    changeset
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+\.[^\s]+$/, message: "must be a valid email address")
    |> validate_length(:email, max: 255)
  end

  defp validate_segment(changeset) do
    validate_inclusion(changeset, :segment, @valid_segments)
  end

  defp validate_status(changeset) do
    validate_inclusion(changeset, :status, @valid_statuses)
  end

  defp validate_response_type(changeset) do
    case get_field(changeset, :response_type) do
      nil ->
        changeset

      _type ->
        validate_inclusion(changeset, :response_type, @valid_response_types)
    end
  end

  defp validate_linkedin_url(changeset) do
    case get_change(changeset, :linkedin_url) do
      nil ->
        changeset

      url ->
        if String.starts_with?(url, "https://linkedin.com/") or
             String.starts_with?(url, "https://www.linkedin.com/") do
          changeset
        else
          add_error(changeset, :linkedin_url, "must be a valid LinkedIn URL")
        end
    end
  end

  defp validate_interview_duration(changeset) do
    case get_field(changeset, :interview_duration) do
      nil ->
        changeset

      _duration ->
        validate_number(changeset, :interview_duration,
          greater_than: 0,
          less_than_or_equal_to: 480,
          message: "must be between 1 and 480 minutes"
        )
    end
  end
end
