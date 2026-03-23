# TACH:PROPERTY_OK - LiveView UI module, not a pure function
# TACH:INTEGRATION_OK - Cross-app refs are standard LiveView patterns
defmodule PrismaticWeb.DisclosureLive do
  @moduledoc """
  Disclosure Workflow LiveView - Multi-stage legal disclosure management.

  ## Features

  - Multi-stage workflow visualization (draft → review → approved → published)
  - Approval workflow interface with decision tracking
  - Document redaction management with auto-suggestions
  - Stakeholder notification tracking
  - Publication management with multi-channel delivery
  - Compliance verification and audit trail

  ## Workflow States

  ```
  draft → review → approved → published
           ↓        ↓
          rejected  needs_revision
  ```

  ## Integration

  - `PrismaticWeb.Schemas.Disclosure` - Data schema
  - `PrismaticWeb.Contexts.Disclosure` - Business logic
  - `PrismaticWeb.Schemas.Investigation` - Investigation link
  - Phoenix.PubSub - Real-time updates

  ## Event Handlers

  - `create_disclosure` - Create disclosure from investigation (PLAT-2019 ✅)
  - `advance_stage` - Advance workflow stage with gates (PLAT-2020 ✅)
  - `submit_approval` - Submit approval decision (PLAT-2021 ✅)
  - `add_redaction` - Add document redaction (PLAT-2022 ✅)
  - `notify_stakeholder` - Send stakeholder notification (PLAT-2023 ✅)
  - `publish_disclosure` - Publish to stakeholders (PLAT-2024 ✅)

  ## Data Loading

  - `load_disclosure` - Load disclosure from database (PLAT-2025 ✅)
  - `load_disclosures` - List all disclosures with filters
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Contexts.Disclosure

  # ARCHER SUPREME SECURITY: Secure disclosure validation
  alias PrismaticWeb.Security.DisclosureValidator

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Disclosure Workflow")
      |> assign(:disclosures, [])
      |> assign(:selected_disclosure, nil)
      |> assign(:current_stage, nil)
      |> assign(:workflow_steps, build_workflow_steps())
      |> assign(:pending_approvals, [])
      |> assign(:redactions, [])
      |> assign(:stakeholders, [])
      |> assign(:filter_status, "all")
      |> assign(:filter_stage, "all")
      |> assign(:error_message, nil)

    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "disclosure:updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "disclosure:approvals")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "disclosure:publications")
    end

    socket =
      try do
        load_disclosures(socket)
      rescue
        e ->
          Logger.warning("DisclosureLive mount data load failed: #{inspect(e)}")
          assign(socket, :disclosures, [])
      end

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"id" => disclosure_id} = params, _uri, socket) do
    socket =
      socket
      |> load_disclosure(disclosure_id)
      |> apply_filters(params)

    {:noreply, socket}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    socket =
      socket
      |> load_disclosures()
      |> apply_filters(params)

    {:noreply, socket}
  end

  # Real-time PubSub Event Handlers

  @impl true
  def handle_info({:disclosure_updated, disclosure}, socket) do
    socket =
      socket
      |> update_disclosure_list(disclosure)
      |> put_flash(:info, "Disclosure #{disclosure.disclosure_id} updated")

    {:noreply, socket}
  end

  def handle_info({:approval_received, approval}, socket) do
    socket =
      socket
      |> add_approval(approval)
      |> put_flash(:info, "Approval received from #{approval.approver}")

    {:noreply, socket}
  end

  def handle_info({:disclosure_published, disclosure_id}, socket) do
    socket =
      socket
      |> put_flash(:info, "Disclosure #{disclosure_id} published successfully")
      |> load_disclosures()

    {:noreply, socket}
  end

  def handle_info(msg, socket) do
    Logger.debug("DisclosureLive received unhandled message: #{inspect(msg)}")
    {:noreply, socket}
  end

  # User Event Handlers

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_disclosure", %{"investigation_id" => inv_id}, socket) do
    # PLAT-2019 ✅: Disclosure creation with redaction workflow
    created_by = get_current_user_email(socket)

    case Disclosure.create_from_investigation(inv_id, created_by: created_by) do
      {:ok, disclosure} ->
        Logger.info("Created disclosure #{disclosure.disclosure_id} from investigation #{inv_id}")

        # Broadcast creation event
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "disclosure:updates",
          {:disclosure_updated, disclosure}
        )

        socket =
          socket
          |> load_disclosures()
          |> put_flash(:info, "Disclosure created successfully: #{disclosure.disclosure_id}")
          |> assign(:selected_disclosure, disclosure)

        {:noreply, socket}

      {:error, changeset} ->
        errors = format_changeset_errors(changeset)

        Logger.error("Failed to create disclosure: #{inspect(errors)}")

        socket = put_flash(socket, :error, "Failed to create disclosure: #{errors}")

        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("advance_stage", %{"disclosure_id" => disc_id}, socket) do
    # PLAT-2020 ✅: Stage advancement with approval gates
    advanced_by = get_current_user_email(socket)

    with {:ok, disclosure} <- Disclosure.get_disclosure(disc_id),
         {:ok, updated_disclosure} <- Disclosure.advance_stage(disclosure, advanced_by) do
      Logger.info("Advanced disclosure #{disc_id} from #{disclosure.stage} to #{updated_disclosure.stage}")

      # Broadcast stage advancement
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "disclosure:updates",
        {:disclosure_updated, updated_disclosure}
      )

      socket =
        socket
        |> load_disclosures()
        |> load_disclosure_by_struct(updated_disclosure)
        |> put_flash(
          :info,
          "Stage advanced: #{disclosure.stage} → #{updated_disclosure.stage}"
        )

      {:noreply, socket}
    else
      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Disclosure not found")}

      {:error, :insufficient_approvals} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "Cannot advance: insufficient approvals. More approvals required."
         )}

      {:error, changeset} when is_struct(changeset, Ecto.Changeset) ->
        errors = format_changeset_errors(changeset)
        {:noreply, put_flash(socket, :error, "Failed to advance stage: #{errors}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Cannot advance: #{inspect(reason)}")}
    end
  end

  def handle_event(
        "submit_approval",
        %{"disclosure_id" => disc_id, "decision" => decision, "comment" => comment},
        socket
      ) do
    # PLAT-2021 ✅: Approval submission with decision tracking
    approver = get_current_user_email(socket)
    # ARCHER SUPREME SECURITY: Validate approval decision before atom conversion
    decision_atom = DisclosureValidator.validate_decision_with_fallback(decision, :needs_revision)

    with {:ok, disclosure} <- Disclosure.get_disclosure(disc_id),
         {:ok, updated_disclosure} <-
           Disclosure.submit_approval(disclosure, decision_atom, approver, comment) do
      Logger.info("Approval submitted for disclosure #{disc_id}: #{decision} by #{approver}")

      # Broadcast approval event
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "disclosure:approvals",
        {:approval_received, %{disclosure_id: disc_id, decision: decision, approver: approver}}
      )

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "disclosure:updates",
        {:disclosure_updated, updated_disclosure}
      )

      socket =
        socket
        |> load_disclosures()
        |> load_disclosure_by_struct(updated_disclosure)
        |> put_flash(
          :info,
          "Approval #{decision} submitted by #{approver}"
        )

      {:noreply, socket}
    else
      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Disclosure not found")}

      {:error, %Ecto.Changeset{} = changeset} ->
        errors = format_changeset_errors(changeset)
        {:noreply, put_flash(socket, :error, "Approval failed: #{errors}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Approval failed: #{inspect(reason)}")}
    end
  rescue
    ArgumentError ->
      {:noreply, put_flash(socket, :error, "Invalid decision: #{decision}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("add_redaction", params, socket) do
    # PLAT-2022 ✅: Document redaction functionality
    created_by = get_current_user_email(socket)
    disclosure = socket.assigns.selected_disclosure

    redaction_attrs = %{
      "document_id" => params["document_id"],
      "location" => parse_location(params["location"]),
      "reason" => params["reason"],
      "type" => params["type"] || "sensitive_info"
    }

    case Disclosure.add_redaction(disclosure, redaction_attrs, created_by) do
      {:ok, updated_disclosure} ->
        Logger.info("Added redaction to disclosure #{disclosure.disclosure_id}")

        # Broadcast update
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "disclosure:updates",
          {:disclosure_updated, updated_disclosure}
        )

        socket =
          socket
          |> load_disclosure_by_struct(updated_disclosure)
          |> put_flash(:info, "Redaction added successfully")

        {:noreply, socket}

      {:error, changeset} ->
        errors = format_changeset_errors(changeset)

        socket = put_flash(socket, :error, "Failed to add redaction: #{errors}")

        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("suggest_redactions", %{"document_id" => document_id}, socket) do
    # Auto-suggest redactions based on patterns
    disclosure = socket.assigns.selected_disclosure

    document =
      Enum.find(disclosure.documents, fn doc ->
        Map.get(doc, :id) == document_id or Map.get(doc, "id") == document_id
      end)

    case document do
      nil ->
        {:noreply, put_flash(socket, :error, "Document not found")}

      document ->
        content = Map.get(document, :content, "")

        {:ok, suggestions} = Disclosure.suggest_redactions(content)

        socket =
          socket
          |> assign(:redaction_suggestions, suggestions)
          |> put_flash(
            :info,
            "Found #{length(suggestions)} suggested redactions"
          )

        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("notify_stakeholder", %{"stakeholder_id" => stakeholder_id}, socket) do
    # PLAT-2023 ✅: Stakeholder notification system
    disclosure = socket.assigns.selected_disclosure
    channel = :email

    case Disclosure.notify_stakeholder(disclosure, stakeholder_id, channel) do
      {:ok, updated_disclosure} ->
        Logger.info("Sent notification to stakeholder #{stakeholder_id}")

        socket =
          socket
          |> load_disclosure_by_struct(updated_disclosure)
          |> put_flash(:info, "Notification sent successfully")

        {:noreply, socket}

      {:error, :stakeholder_not_found} ->
        {:noreply, put_flash(socket, :error, "Stakeholder not found")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Notification failed: #{inspect(reason)}")}
    end
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("publish_disclosure", %{"disclosure_id" => disc_id, "channels" => channels_str}, socket) do
    # PLAT-2024 ✅: Disclosure publication to stakeholders
    published_by = get_current_user_email(socket)
    channels = parse_channels(channels_str)

    with {:ok, disclosure} <- Disclosure.get_disclosure(disc_id),
         {:ok, updated_disclosure} <- Disclosure.publish(disclosure, channels, published_by) do
      Logger.info("Published disclosure #{disc_id} via channels: #{inspect(channels)}")

      # Broadcast publication event
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "disclosure:publications",
        {:disclosure_published, disc_id}
      )

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "disclosure:updates",
        {:disclosure_updated, updated_disclosure}
      )

      socket =
        socket
        |> load_disclosures()
        |> load_disclosure_by_struct(updated_disclosure)
        |> put_flash(
          :info,
          "Disclosure published successfully to #{length(updated_disclosure.stakeholders)} stakeholders"
        )

      {:noreply, socket}
    else
      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Disclosure not found")}

      {:error, :not_approved} ->
        {:noreply, put_flash(socket, :error, "Cannot publish: disclosure must be approved first")}

      {:error, :no_stakeholders} ->
        {:noreply, put_flash(socket, :error, "Cannot publish: no stakeholders configured")}

      {:error, %Ecto.Changeset{} = changeset} ->
        errors = format_changeset_errors(changeset)
        {:noreply, put_flash(socket, :error, "Publication failed: #{errors}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Publication failed: #{inspect(reason)}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("add_stakeholder", params, socket) do
    disclosure = socket.assigns.selected_disclosure
    added_by = get_current_user_email(socket)

    stakeholder_attrs = %{
      "name" => params["name"],
      "email" => params["email"],
      "organization" => params["organization"],
      "role" => params["role"]
    }

    case Disclosure.add_stakeholder(disclosure, stakeholder_attrs, added_by) do
      {:ok, updated_disclosure} ->
        socket =
          socket
          |> load_disclosure_by_struct(updated_disclosure)
          |> put_flash(:info, "Stakeholder added successfully")

        {:noreply, socket}

      {:error, changeset} ->
        errors = format_changeset_errors(changeset)
        {:noreply, put_flash(socket, :error, "Failed to add stakeholder: #{errors}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_status", %{"status" => status}, socket) do
    socket =
      socket
      |> assign(:filter_status, status)
      |> load_disclosures()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_stage", %{"stage" => stage}, socket) do
    socket =
      socket
      |> assign(:filter_stage, stage)
      |> load_disclosures()

    {:noreply, socket}
  end

  # Private Functions - Data Loading

  # PLAT-2025 ✅: Disclosure loading from database
  defp load_disclosures(socket) do
    filters =
      []
      |> maybe_add_status_filter(socket.assigns.filter_status)
      |> maybe_add_stage_filter(socket.assigns.filter_stage)

    disclosures = Disclosure.list_disclosures(filters)

    assign(socket, :disclosures, disclosures)
  end

  defp load_disclosure(socket, disc_id) do
    # PLAT-2025 ✅: Disclosure loading from database
    case Disclosure.get_disclosure(disc_id) do
      {:ok, disclosure} ->
        socket
        |> assign(:selected_disclosure, disclosure)
        |> assign(:current_stage, disclosure.stage)
        |> assign(:redactions, disclosure.redactions)
        |> assign(:stakeholders, disclosure.stakeholders)
        |> assign(:pending_approvals, disclosure.approvals)

      {:error, :not_found} ->
        socket
        |> put_flash(:error, "Disclosure not found")
        |> assign(:selected_disclosure, nil)
    end
  end

  defp load_disclosure_by_struct(socket, disclosure) do
    socket
    |> assign(:selected_disclosure, disclosure)
    |> assign(:current_stage, disclosure.stage)
    |> assign(:redactions, disclosure.redactions)
    |> assign(:stakeholders, disclosure.stakeholders)
    |> assign(:pending_approvals, disclosure.approvals)
  end

  defp maybe_add_status_filter(filters, "all"), do: filters

  defp maybe_add_status_filter(filters, status) do
    # ARCHER SUPREME SECURITY: Validate status before atom conversion
    case DisclosureValidator.validate_status(status) do
      {:ok, status_atom} -> Keyword.put(filters, :status, status_atom)
      {:error, :invalid_status} -> filters
    end
  end

  defp maybe_add_stage_filter(filters, "all"), do: filters

  defp maybe_add_stage_filter(filters, stage) do
    # ARCHER SUPREME SECURITY: Validate stage before atom conversion
    case DisclosureValidator.validate_stage(stage) do
      {:ok, stage_atom} -> Keyword.put(filters, :stage, stage_atom)
      {:error, :invalid_stage} -> filters
    end
  end

  defp apply_filters(socket, params) do
    socket
    |> assign(:filter_status, Map.get(params, "status", "all"))
    |> assign(:filter_stage, Map.get(params, "stage", "all"))
  end

  # Private Functions - Real-time Updates

  defp update_disclosure_list(socket, disclosure) do
    disclosures =
      [disclosure | socket.assigns.disclosures]
      |> Enum.uniq_by(& &1.id)
      |> Enum.sort_by(& &1.updated_at, {:desc, DateTime})

    assign(socket, :disclosures, disclosures)
  end

  defp add_approval(socket, approval) do
    approvals = [approval | socket.assigns.pending_approvals]
    assign(socket, :pending_approvals, approvals)
  end

  # Private Functions - Helpers

  defp get_current_user_email(socket) do
    case Map.get(socket.assigns, :current_user) do
      %{email: email} -> email
      _ -> "system@prismatic.local"
    end
  end

  defp format_changeset_errors(changeset) do
    Enum.map_join(changeset.errors, ", ", fn {field, {message, _}} ->
      "#{field}: #{message}"
    end)
  end

  defp parse_location(location_str) when is_binary(location_str) do
    case Jason.decode(location_str) do
      {:ok, location} -> location
      {:error, _} -> %{}
    end
  end

  defp parse_location(location) when is_map(location), do: location
  defp parse_location(_), do: %{}

  defp parse_channels(channels_str) when is_binary(channels_str) do
    # ARCHER SUPREME SECURITY: Validate channels before atom conversion
    channels =
      channels_str
      |> String.split(",")
      |> DisclosureValidator.validate_channels()

    if Enum.empty?(channels), do: [:email], else: channels
  end

  defp parse_channels(channels) when is_list(channels), do: channels
  defp parse_channels(_), do: [:email]

  defp build_workflow_steps do
    [
      %{stage: :draft, name: "Draft", description: "Initial creation and document upload"},
      %{stage: :review, name: "Review", description: "Approval workflow and stakeholder identification"},
      %{stage: :approved, name: "Approved", description: "Final review and publication preparation"},
      %{stage: :published, name: "Published", description: "Public release and stakeholder notification"}
    ]
  end
end
