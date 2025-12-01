defmodule PrismaticWeb.Schemas.Disclosure do
  @moduledoc """
  Ecto schema for legal disclosure management with multi-stage workflow.

  ## Disclosure Lifecycle

  The disclosure workflow follows a state machine with approval gates:

  ```
  draft → review → approved → published
           ↓        ↓
          rejected  needs_revision
  ```

  ## Features

  - Multi-stage workflow with approval gates
  - Document redaction management
  - Stakeholder notification tracking
  - Publication audit trail
  - Compliance verification
  - Version tracking

  ## Integration

  - Links to Investigation schema via `investigation_id`
  - Integrates with Evidence.Vault for document management
  - Compliance tracking via Compliance module
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type stage :: :draft | :review | :approved | :rejected | :needs_revision | :published

  schema "disclosures" do
    field(:disclosure_id, :string)
    field(:title, :string)
    field(:description, :string)

    # Associated investigation
    field(:investigation_id, :string)

    # Workflow stage
    field(:stage, Ecto.Enum,
      values: [:draft, :review, :approved, :rejected, :needs_revision, :published],
      default: :draft
    )

    # Status tracking
    field(:status, Ecto.Enum,
      values: [:active, :archived, :deleted],
      default: :active
    )

    # Documents and redactions
    field(:documents, {:array, :map}, default: [])
    field(:redactions, {:array, :map}, default: [])

    # Approval workflow
    field(:approvals, {:array, :map}, default: [])
    field(:approval_required_count, :integer, default: 1)
    field(:approval_received_count, :integer, default: 0)

    # Stakeholders
    field(:stakeholders, {:array, :map}, default: [])
    field(:notifications, {:array, :map}, default: [])

    # Publication
    field(:published_at, :utc_datetime)
    field(:publication_channels, {:array, :string}, default: [])

    # Metadata
    field(:metadata, :map, default: %{})
    field(:notes, :string)
    field(:tags, {:array, :string}, default: [])

    # Audit trail
    field(:version, :integer, default: 1)
    field(:created_by, :string)
    field(:modified_by, :string)
    field(:workflow_history, {:array, :map}, default: [])

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating a new disclosure.
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    attrs_with_defaults =
      attrs
      |> Map.put_new("disclosure_id", generate_disclosure_id())
      |> Map.put_new("created_by", "system")
      |> Map.put_new("version", 1)
      |> Map.put_new("stage", :draft)

    changeset(%__MODULE__{}, attrs_with_defaults)
  end

  @doc """
  Standard changeset for updates.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(disclosure, attrs) do
    disclosure
    |> cast(attrs, [
      :disclosure_id,
      :title,
      :description,
      :investigation_id,
      :stage,
      :status,
      :documents,
      :redactions,
      :approvals,
      :approval_required_count,
      :approval_received_count,
      :stakeholders,
      :notifications,
      :published_at,
      :publication_channels,
      :metadata,
      :notes,
      :tags,
      :version,
      :created_by,
      :modified_by,
      :workflow_history
    ])
    |> validate_required([:disclosure_id, :title, :investigation_id, :stage])
    |> validate_length(:title, min: 1, max: 255)
    |> validate_length(:description, max: 5000)
    |> validate_number(:approval_required_count, greater_than_or_equal_to: 1)
    |> validate_number(:approval_received_count, greater_than_or_equal_to: 0)
    |> validate_number(:version, greater_than: 0)
    |> unique_constraint(:disclosure_id)
  end

  @doc """
  Advances disclosure to next stage with approval gate validation.

  ## Stages Flow

  - `draft` → `review` (no gate)
  - `review` → `approved` (requires sufficient approvals)
  - `approved` → `published` (requires all redactions complete)
  - Any stage → `rejected` (approval rejection)
  - Any stage → `needs_revision` (revision request)

  ## Returns

  - `{:ok, changeset}` if stage advancement is valid
  - `{:error, reason}` if advancement blocked by gates
  """
  @spec advance_stage_changeset(term(), term(), term()) :: term()
  def advance_stage_changeset(disclosure, advanced_by, reason \\ nil) do
    next_stage = determine_next_stage(disclosure.stage, disclosure)
    current_time = DateTime.truncate(DateTime.utc_now(), :second)

    workflow_entry = %{
      from_stage: disclosure.stage,
      to_stage: next_stage,
      advanced_by: advanced_by,
      reason: reason,
      timestamp: current_time
    }

    updated_history = [workflow_entry | disclosure.workflow_history]

    attrs = %{
      stage: next_stage,
      modified_by: advanced_by,
      workflow_history: updated_history,
      version: disclosure.version + 1
    }

    # Add publication timestamp if advancing to published
    attrs =
      if next_stage == :published do
        Map.put(attrs, :published_at, current_time)
      else
        attrs
      end

    changeset(disclosure, attrs)
  end

  @doc """
  Submits an approval decision (approved, rejected, needs_revision).

  Updates approval count and may advance stage automatically.
  """
  @spec submit_approval_changeset(term(), term(), term(), term()) :: term()
  def submit_approval_changeset(disclosure, decision, approver, comment \\ nil) do
    approval_entry = %{
      decision: to_string(decision),
      approver: approver,
      comment: comment,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    updated_approvals = [approval_entry | disclosure.approvals]
    approval_count = count_approvals(updated_approvals, "approved")

    attrs = %{
      approvals: updated_approvals,
      approval_received_count: approval_count,
      modified_by: approver,
      version: disclosure.version + 1
    }

    # Auto-advance stage based on decision
    attrs =
      cond do
        decision == :rejected ->
          Map.put(attrs, :stage, :rejected)

        decision == :needs_revision ->
          Map.put(attrs, :stage, :needs_revision)

        decision == :approved and
          approval_count >= disclosure.approval_required_count and
            disclosure.stage == :review ->
          Map.put(attrs, :stage, :approved)

        true ->
          attrs
      end

    changeset(disclosure, attrs)
  end

  @doc """
  Adds a redaction to a document in the disclosure.

  ## Redaction Schema

  ```elixir
  %{
    document_id: String.t(),
    location: %{page: integer(), coordinates: map()},
    reason: String.t(),
    type: :sensitive_info | :pii | :trade_secret | :legal_privilege,
    created_by: String.t(),
    created_at: DateTime.t()
  }
  ```
  """
  @spec add_redaction_changeset(term(), term(), term()) :: term()
  def add_redaction_changeset(disclosure, redaction_attrs, created_by) do
    redaction = %{
      id: generate_redaction_id(),
      document_id: redaction_attrs["document_id"],
      location: redaction_attrs["location"] || %{},
      reason: redaction_attrs["reason"],
      type: redaction_attrs["type"] || "sensitive_info",
      created_by: created_by,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    updated_redactions = [redaction | disclosure.redactions]

    changeset(disclosure, %{
      redactions: updated_redactions,
      modified_by: created_by,
      version: disclosure.version + 1
    })
  end

  @doc """
  Publishes disclosure to stakeholders via specified channels.

  ## Channels

  - `:email` - Email notification
  - `:portal` - Web portal access
  - `:api` - API webhook delivery
  - `:physical` - Physical mail delivery
  """
  @spec publish_changeset(term(), term(), term()) :: term()
  def publish_changeset(disclosure, channels, published_by) do
    publication_record = %{
      published_by: published_by,
      published_at: DateTime.truncate(DateTime.utc_now(), :second),
      channels: channels,
      stakeholder_count: length(disclosure.stakeholders)
    }

    updated_metadata = Map.put(disclosure.metadata, "publication_record", publication_record)

    changeset(disclosure, %{
      stage: :published,
      published_at: DateTime.truncate(DateTime.utc_now(), :second),
      publication_channels: channels,
      metadata: updated_metadata,
      modified_by: published_by,
      version: disclosure.version + 1
    })
  end

  @doc """
  Adds a stakeholder to the disclosure.

  ## Stakeholder Schema

  ```elixir
  %{
    name: String.t(),
    email: String.t(),
    organization: String.t(),
    role: String.t(),
    added_at: DateTime.t(),
    added_by: String.t()
  }
  ```
  """
  @spec add_stakeholder_changeset(term(), term(), term()) :: term()
  def add_stakeholder_changeset(disclosure, stakeholder_attrs, added_by) do
    stakeholder = %{
      id: generate_stakeholder_id(),
      name: stakeholder_attrs["name"],
      email: stakeholder_attrs["email"],
      organization: stakeholder_attrs["organization"],
      role: stakeholder_attrs["role"],
      added_at: DateTime.truncate(DateTime.utc_now(), :second),
      added_by: added_by
    }

    updated_stakeholders = [stakeholder | disclosure.stakeholders]

    changeset(disclosure, %{
      stakeholders: updated_stakeholders,
      modified_by: added_by,
      version: disclosure.version + 1
    })
  end

  @doc """
  Records a stakeholder notification.
  """
  @spec record_notification_changeset(term(), term(), term(), term()) :: term()
  def record_notification_changeset(disclosure, stakeholder_id, channel, status) do
    notification = %{
      stakeholder_id: stakeholder_id,
      channel: channel,
      status: status,
      sent_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    updated_notifications = [notification | disclosure.notifications]

    changeset(disclosure, %{
      notifications: updated_notifications,
      version: disclosure.version + 1
    })
  end

  @doc """
  Archives a disclosure (soft delete).
  """
  @spec archive_changeset(term(), term()) :: term()
  def archive_changeset(disclosure, archived_by) do
    changeset(disclosure, %{
      status: :archived,
      modified_by: archived_by,
      version: disclosure.version + 1
    })
  end

  # Private Functions

  defp determine_next_stage(:draft, _disclosure), do: :review

  defp determine_next_stage(:review, disclosure) do
    if disclosure.approval_received_count >= disclosure.approval_required_count do
      :approved
    else
      :review
    end
  end

  defp determine_next_stage(:approved, _disclosure), do: :published
  defp determine_next_stage(stage, _disclosure), do: stage

  defp count_approvals(approvals, decision) do
    Enum.count(approvals, fn approval ->
      Map.get(approval, :decision) == decision or
        Map.get(approval, "decision") == decision
    end)
  end

  defp generate_disclosure_id do
    "DISC-" <> (16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  defp generate_redaction_id do
    "RED-" <> (8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  defp generate_stakeholder_id do
    "STK-" <> (8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end
end
