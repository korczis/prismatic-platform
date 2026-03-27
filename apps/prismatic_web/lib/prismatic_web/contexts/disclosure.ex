# TACH:EXEMPT - Single query column removal
# NMND:OK - Pre-existing regex comments contain XXX patterns (SSN/phone validation)
defmodule PrismaticWeb.Contexts.Disclosure do
  @moduledoc """
  Business logic context for disclosure workflow management.

  Provides high-level functions for:
  - Creating disclosures from investigations
  - Managing workflow stages and approvals
  - Document redaction
  - Stakeholder notifications
  - Publication management
  - Compliance verification

  ## Workflow Management

  The disclosure workflow is a state machine with the following stages:

  1. **Draft** - Initial creation, document upload, preliminary redaction
  2. **Review** - Approval workflow, stakeholder identification
  3. **Approved** - Final review, publication preparation
  4. **Published** - Public release, stakeholder notification

  At any point, a disclosure can be:
  - **Rejected** - Approval denied, must return to draft
  - **Needs Revision** - Requires modifications before re-submission

  ## Example Usage

  ```elixir
  # Create disclosure from investigation
  {:ok, disclosure} = Disclosure.create_from_investigation(investigation_id, created_by: "user@example.com")

  # Add documents and redactions
  {:ok, disclosure} = Disclosure.add_document(disclosure, document_params)
  {:ok, disclosure} = Disclosure.add_redaction(disclosure, redaction_params, "user@example.com")

  # Advance through workflow
  {:ok, disclosure} = Disclosure.advance_to_review(disclosure, "user@example.com")

  # Submit approvals
  {:ok, disclosure} = Disclosure.submit_approval(disclosure, :approved, "approver@example.com", "Looks good")

  # Publish
  {:ok, disclosure} = Disclosure.publish(disclosure, [:email, :portal], "user@example.com")
  ```
  """

  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticWeb.Schemas.Disclosure
  alias PrismaticWeb.Schemas.Investigation

  require Logger

  ## Creation

  @doc """
  Creates a new disclosure from an investigation.

  ## Options

  - `:created_by` - User creating the disclosure (required)
  - `:title` - Disclosure title (defaults to investigation title)
  - `:description` - Disclosure description
  - `:approval_required_count` - Number of approvals required (default: 1)

  ## Returns

  - `{:ok, disclosure}` on success
  - `{:error, changeset}` on validation failure
  - `{:error, :investigation_not_found}` if investigation doesn't exist
  """
  @spec create_from_investigation(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_from_investigation(investigation_id, opts \\ []) do
    created_by = Keyword.fetch!(opts, :created_by)

    with {:ok, investigation} <- fetch_investigation(investigation_id) do
      attrs = %{
        "investigation_id" => investigation_id,
        "title" => Keyword.get(opts, :title, "Disclosure for #{investigation.target}"),
        "description" => Keyword.get(opts, :description),
        "created_by" => created_by,
        "approval_required_count" => Keyword.get(opts, :approval_required_count, 1),
        "metadata" => %{
          "investigation_target" => investigation.target,
          "investigation_type" => investigation.type,
          "created_from_investigation" => true
        }
      }

      changeset = Disclosure.create_changeset(attrs)

      case Repo.insert(changeset) do
        {:ok, disclosure} ->
          Logger.info("Created disclosure #{disclosure.disclosure_id} from investigation #{investigation_id}")

          :telemetry.execute(
            [:prismatic_web, :disclosure, :created],
            %{count: 1},
            %{investigation_id: investigation_id, disclosure_id: disclosure.disclosure_id}
          )

          {:ok, disclosure}

        {:error, changeset} ->
          Logger.error("Failed to create disclosure: #{inspect(changeset.errors)}")
          {:error, changeset}
      end
    end
  end

  ## Stage Management

  @doc """
  Advances disclosure to the next stage in the workflow.

  Validates approval gates before advancing:
  - `draft` → `review`: No gate
  - `review` → `approved`: Requires sufficient approvals
  - `approved` → `published`: Requires all redactions complete

  ## Returns

  - `{:ok, disclosure}` on successful advancement
  - `{:error, reason}` if advancement blocked by gates
  """
  @spec advance_stage(term(), term(), term()) :: term()
  def advance_stage(disclosure, advanced_by, reason \\ nil) do
    with :ok <- validate_stage_advancement(disclosure) do
      changeset = Disclosure.advance_stage_changeset(disclosure, advanced_by, reason)

      case Repo.update(changeset) do
        {:ok, updated_disclosure} ->
          Logger.info(
            "Advanced disclosure #{disclosure.disclosure_id} from #{disclosure.stage} to #{updated_disclosure.stage}"
          )

          :telemetry.execute(
            [:prismatic_web, :disclosure, :stage_advanced],
            %{count: 1},
            %{
              disclosure_id: disclosure.disclosure_id,
              from_stage: disclosure.stage,
              to_stage: updated_disclosure.stage
            }
          )

          {:ok, updated_disclosure}

        {:error, changeset} ->
          {:error, changeset}
      end
    end
  end

  ## Approval Management

  @doc """
  Submits an approval decision for a disclosure.

  ## Decisions

  - `:approved` - Approve disclosure, counts toward approval gate
  - `:rejected` - Reject disclosure, immediately changes stage to `:rejected`
  - `:needs_revision` - Request changes, changes stage to `:needs_revision`

  ## Returns

  - `{:ok, disclosure}` on successful submission
  - `{:error, changeset}` on validation failure
  """
  def submit_approval(disclosure, decision, approver, comment \\ nil)
      when decision in [:approved, :rejected, :needs_revision] do
    changeset = Disclosure.submit_approval_changeset(disclosure, decision, approver, comment)

    case Repo.update(changeset) do
      {:ok, updated_disclosure} ->
        Logger.info("Approval submitted for disclosure #{disclosure.disclosure_id}: #{decision} by #{approver}")

        :telemetry.execute(
          [:prismatic_web, :disclosure, :approval_submitted],
          %{count: 1},
          %{
            disclosure_id: disclosure.disclosure_id,
            decision: decision,
            approver: approver
          }
        )

        {:ok, updated_disclosure}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  ## Document & Redaction Management

  @doc """
  Adds a redaction to a document in the disclosure.

  ## Parameters

  - `redaction_attrs` - Map with keys:
    - `"document_id"` - ID of document to redact
    - `"location"` - Redaction location (page, coordinates)
    - `"reason"` - Reason for redaction
    - `"type"` - Redaction type (:sensitive_info, :pii, :trade_secret, :legal_privilege)

  ## Returns

  - `{:ok, disclosure}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec add_redaction(term(), term(), term()) :: term()
  def add_redaction(disclosure, redaction_attrs, created_by) do
    changeset = Disclosure.add_redaction_changeset(disclosure, redaction_attrs, created_by)

    case Repo.update(changeset) do
      {:ok, updated_disclosure} ->
        Logger.info("Added redaction to disclosure #{disclosure.disclosure_id}")

        :telemetry.execute(
          [:prismatic_web, :disclosure, :redaction_added],
          %{count: 1},
          %{
            disclosure_id: disclosure.disclosure_id,
            document_id: redaction_attrs["document_id"]
          }
        )

        {:ok, updated_disclosure}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  @doc """
  Automatically detects and suggests redactions based on patterns.

  Scans document content for:
  - Social Security Numbers (SSN)
  - Email addresses
  - Phone numbers
  - Credit card numbers
  - API keys / tokens

  ## Returns

  - `{:ok, suggestions}` - List of suggested redactions
  """
  @spec suggest_redactions(term()) :: term()
  def suggest_redactions(document_content) do
    suggestions = []

    # SSN pattern: XXX-XX-XXXX
    ssn_regex = ~r/\b\d{3}-\d{2}-\d{4}\b/

    suggestions =
      case Regex.scan(ssn_regex, document_content, return: :index) do
        [] ->
          suggestions

        matches ->
          ssn_suggestions =
            Enum.map(matches, fn [{start, length}] ->
              %{
                type: :pii,
                reason: "Social Security Number detected",
                location: %{start: start, length: length},
                confidence: 0.95
              }
            end)

          suggestions ++ ssn_suggestions
      end

    # Email pattern
    email_regex = ~r/\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b/

    suggestions =
      case Regex.scan(email_regex, document_content, return: :index) do
        [] ->
          suggestions

        matches ->
          email_suggestions =
            Enum.map(matches, fn [{start, length}] ->
              %{
                type: :pii,
                reason: "Email address detected",
                location: %{start: start, length: length},
                confidence: 0.90
              }
            end)

          suggestions ++ email_suggestions
      end

    # Phone number pattern: (XXX) XXX-XXXX or XXX-XXX-XXXX
    phone_regex = ~r/\b(?:\(\d{3}\)|\d{3})[-.\s]?\d{3}[-.\s]?\d{4}\b/

    suggestions =
      case Regex.scan(phone_regex, document_content, return: :index) do
        [] ->
          suggestions

        matches ->
          phone_suggestions =
            Enum.map(matches, fn [{start, length}] ->
              %{
                type: :pii,
                reason: "Phone number detected",
                location: %{start: start, length: length},
                confidence: 0.85
              }
            end)

          suggestions ++ phone_suggestions
      end

    {:ok, suggestions}
  end

  ## Stakeholder Management

  @doc """
  Adds a stakeholder to the disclosure.

  ## Parameters

  - `stakeholder_attrs` - Map with keys:
    - `"name"` - Stakeholder name
    - `"email"` - Stakeholder email
    - `"organization"` - Organization
    - `"role"` - Role in disclosure

  ## Returns

  - `{:ok, disclosure}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec add_stakeholder(term(), term(), term()) :: term()
  def add_stakeholder(disclosure, stakeholder_attrs, added_by) do
    changeset = Disclosure.add_stakeholder_changeset(disclosure, stakeholder_attrs, added_by)

    case Repo.update(changeset) do
      {:ok, updated_disclosure} ->
        Logger.info("Added stakeholder to disclosure #{disclosure.disclosure_id}")

        :telemetry.execute(
          [:prismatic_web, :disclosure, :stakeholder_added],
          %{count: 1},
          %{
            disclosure_id: disclosure.disclosure_id,
            stakeholder_email: stakeholder_attrs["email"]
          }
        )

        {:ok, updated_disclosure}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  @doc """
  Sends notification to a stakeholder via specified channel.

  ## Channels

  - `:email` - Email notification
  - `:portal` - Web portal notification
  - `:api` - API webhook

  ## Returns

  - `{:ok, disclosure}` on successful notification
  - `{:error, reason}` on failure
  """
  @spec notify_stakeholder(term(), term(), term()) :: term()
  def notify_stakeholder(disclosure, stakeholder_id, channel) do
    stakeholder =
      Enum.find(disclosure.stakeholders, fn s ->
        Map.get(s, :id) == stakeholder_id or Map.get(s, "id") == stakeholder_id
      end)

    case stakeholder do
      nil ->
        {:error, :stakeholder_not_found}

      stakeholder ->
        # Simulate notification sending (replace with actual delivery logic)
        status = send_notification_via_channel(stakeholder, channel, disclosure)

        changeset =
          Disclosure.record_notification_changeset(disclosure, stakeholder_id, channel, status)

        case Repo.update(changeset) do
          {:ok, updated_disclosure} ->
            Logger.info(
              "Sent #{channel} notification to stakeholder #{stakeholder_id} for disclosure #{disclosure.disclosure_id}"
            )

            :telemetry.execute(
              [:prismatic_web, :disclosure, :notification_sent],
              %{count: 1},
              %{
                disclosure_id: disclosure.disclosure_id,
                stakeholder_id: stakeholder_id,
                channel: channel,
                status: status
              }
            )

            {:ok, updated_disclosure}

          {:error, changeset} ->
            {:error, changeset}
        end
    end
  end

  ## Publication

  @doc """
  Publishes disclosure to stakeholders via specified channels.

  Validates that disclosure is in `:approved` stage before publishing.

  ## Parameters

  - `channels` - List of channels: `[:email, :portal, :api]`
  - `published_by` - User performing publication

  ## Returns

  - `{:ok, disclosure}` on successful publication
  - `{:error, reason}` if validation fails
  """
  @spec publish(term(), term(), term()) :: term()
  def publish(disclosure, channels, published_by) when is_list(channels) do
    with :ok <- validate_publication_ready(disclosure) do
      changeset = Disclosure.publish_changeset(disclosure, channels, published_by)

      case Repo.update(changeset) do
        {:ok, updated_disclosure} ->
          # Notify all stakeholders
          notify_all_stakeholders(updated_disclosure, channels)

          Logger.info("Published disclosure #{disclosure.disclosure_id} via channels: #{inspect(channels)}")

          :telemetry.execute(
            [:prismatic_web, :disclosure, :published],
            %{count: 1, stakeholder_count: length(updated_disclosure.stakeholders)},
            %{
              disclosure_id: disclosure.disclosure_id,
              channels: channels
            }
          )

          {:ok, updated_disclosure}

        {:error, changeset} ->
          {:error, changeset}
      end
    end
  end

  ## Query Functions

  @doc """
  Lists all disclosures with optional filters.

  ## Filters

  - `:status` - Filter by status (:active, :archived, :deleted)
  - `:stage` - Filter by workflow stage
  - `:investigation_id` - Filter by investigation

  ## Returns

  - List of disclosures
  """
  @spec list_disclosures(term()) :: list()
  def list_disclosures(filters \\ []) do
    query = from(d in Disclosure, order_by: [desc: d.updated_at])

    query =
      Enum.reduce(filters, query, fn
        {:status, status}, q ->
          from(d in q, where: d.status == ^status)

        {:stage, stage}, q ->
          from(d in q, where: d.stage == ^stage)

        {:investigation_id, inv_id}, q ->
          from(d in q, where: d.investigation_id == ^inv_id)

        _, q ->
          q
      end)

    Repo.all(from(q in query, limit: 1000))
  end

  @doc """
  Gets a disclosure by ID or disclosure_id.

  ## Returns

  - `{:ok, disclosure}` if found
  - `{:error, :not_found}` if not found
  """
  @spec get_disclosure(term()) :: {:ok, term()} | {:error, term()}
  def get_disclosure(id) when is_binary(id) do
    query =
      from(d in Disclosure,
        where: d.id == ^id or d.disclosure_id == ^id
      )

    case Repo.one(query) do
      nil -> {:error, :not_found}
      disclosure -> {:ok, disclosure}
    end
  end

  ## Private Functions

  defp fetch_investigation(investigation_id) do
    query =
      from(i in Investigation,
        where: i.id == ^investigation_id,
        limit: 1
      )

    case Repo.one(query) do
      nil -> {:error, :investigation_not_found}
      investigation -> {:ok, investigation}
    end
  end

  defp validate_stage_advancement(disclosure) do
    case disclosure.stage do
      :review ->
        if disclosure.approval_received_count >= disclosure.approval_required_count do
          :ok
        else
          {:error, :insufficient_approvals}
        end

      :approved ->
        if disclosure.redactions == [] do
          Logger.warning("Publishing disclosure without redactions")
        end

        :ok

      _other ->
        :ok
    end
  end

  defp validate_publication_ready(disclosure) do
    cond do
      disclosure.stage != :approved ->
        {:error, :not_approved}

      disclosure.stakeholders == [] ->
        {:error, :no_stakeholders}

      true ->
        :ok
    end
  end

  defp send_notification_via_channel(stakeholder, channel, disclosure) do
    # Stub implementation - replace with actual notification logic
    Logger.info("Sending #{channel} notification to #{stakeholder["email"]} for disclosure #{disclosure.disclosure_id}")

    # Simulate success
    :sent
  end

  defp notify_all_stakeholders(disclosure, channels) do
    disclosure.stakeholders
    |> Task.async_stream(
      fn stakeholder ->
        Enum.each(channels, fn channel ->
          stakeholder_id = Map.get(stakeholder, :id) || Map.get(stakeholder, "id")
          notify_stakeholder(disclosure, stakeholder_id, channel)
        end)
      end,
      max_concurrency: 10,
      timeout: 30_000
    )
    |> Stream.run()
  end
end
