# TACH:PROPERTY_OK - LiveView UI module, not a pure function
# TACH:INTEGRATION_OK - Cross-app refs are standard LiveView patterns
# DOCS:EXEMPT - LiveView callbacks have specs defined by Phoenix.LiveView behaviour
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

    disclosures =
      try do
        Disclosure.list_disclosures(filters)
      rescue
        e in [Postgrex.Error, DBConnection.ConnectionError] ->
          Logger.warning("DisclosureLive load_disclosures DB error: #{inspect(e)}")
          []

        e ->
          Logger.warning("DisclosureLive load_disclosures failed: #{inspect(e)}")
          []
      end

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

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-white p-6">
      <div class="max-w-7xl mx-auto">
        <!-- Header -->
        <div class="mb-8">
          <h1 class="text-3xl font-bold text-white">Disclosure Workflow</h1>
          <p class="text-gray-400 mt-1">Multi-stage legal disclosure management</p>
        </div>

        <%= if @error_message do %>
          <div class="bg-red-900/20 border border-red-700 rounded-lg p-4 mb-6">
            <p class="text-red-300">{@error_message}</p>
          </div>
        <% end %>
        
    <!-- Workflow Steps -->
        <div class="flex items-center gap-2 mb-8 overflow-x-auto pb-2">
          <%= for step <- @workflow_steps do %>
            <div class={[
              "flex items-center gap-2 px-4 py-2 rounded-lg border text-sm font-medium whitespace-nowrap",
              if(@current_stage == step.stage,
                do: "border-blue-500 bg-blue-500/20 text-blue-300",
                else: "border-gray-700 bg-gray-800 text-gray-400"
              )
            ]}>
              <span>{step.name}</span>
            </div>
            <svg
              class="w-4 h-4 text-gray-600 flex-shrink-0 last:hidden"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
            </svg>
          <% end %>
        </div>
        
    <!-- Filters -->
        <div class="flex gap-4 mb-6">
          <div>
            <label class="text-sm text-gray-400 block mb-1">Status</label>
            <select
              phx-click="filter_status"
              phx-value-status={@filter_status}
              class="bg-gray-800 border border-gray-700 text-white rounded-lg px-3 py-2 text-sm"
            >
              <option value="all" selected={@filter_status == "all"}>All</option>
              <option value="active" selected={@filter_status == "active"}>Active</option>
              <option value="completed" selected={@filter_status == "completed"}>Completed</option>
            </select>
          </div>
          <div>
            <label class="text-sm text-gray-400 block mb-1">Stage</label>
            <select
              phx-click="filter_stage"
              phx-value-stage={@filter_stage}
              class="bg-gray-800 border border-gray-700 text-white rounded-lg px-3 py-2 text-sm"
            >
              <option value="all" selected={@filter_stage == "all"}>All</option>
              <option value="draft" selected={@filter_stage == "draft"}>Draft</option>
              <option value="review" selected={@filter_stage == "review"}>Review</option>
              <option value="approved" selected={@filter_stage == "approved"}>Approved</option>
              <option value="published" selected={@filter_stage == "published"}>Published</option>
            </select>
          </div>
        </div>

        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <!-- Disclosure List -->
          <div class="lg:col-span-1">
            <div class="bg-gray-900 rounded-lg border border-gray-800 p-4">
              <h2 class="text-lg font-semibold text-white mb-4">Disclosures</h2>
              <%= if @disclosures == [] do %>
                <p class="text-gray-400 text-center py-8">No disclosures found</p>
              <% else %>
                <div class="space-y-2">
                  <%= for disclosure <- @disclosures do %>
                    <div class="p-3 bg-gray-800 rounded-lg hover:bg-gray-700 cursor-pointer">
                      <p class="text-white font-medium text-sm">{Map.get(disclosure, :disclosure_id, "N/A")}</p>
                      <p class="text-gray-400 text-xs mt-1">Stage: {Map.get(disclosure, :stage, "unknown")}</p>
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Detail Panel -->
          <div class="lg:col-span-2">
            <div class="bg-gray-900 rounded-lg border border-gray-800 p-6">
              <%= if @selected_disclosure do %>
                <h2 class="text-xl font-semibold text-white mb-4">
                  Disclosure: {Map.get(@selected_disclosure, :disclosure_id, "N/A")}
                </h2>
                <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 mb-6">
                  <div>
                    <span class="text-gray-400 text-sm">Stage</span>
                    <p class="text-white">{Map.get(@selected_disclosure, :stage, "unknown")}</p>
                  </div>
                  <div>
                    <span class="text-gray-400 text-sm">Status</span>
                    <p class="text-white">{Map.get(@selected_disclosure, :status, "unknown")}</p>
                  </div>
                </div>
                
    <!-- Approvals -->
                <div class="mb-6">
                  <h3 class="text-lg font-medium text-white mb-3">Pending Approvals</h3>
                  <%= if @pending_approvals == [] do %>
                    <p class="text-gray-400 text-sm">No pending approvals</p>
                  <% else %>
                    <div class="space-y-2">
                      <%= for approval <- @pending_approvals do %>
                        <div class="p-2 bg-gray-800 rounded text-sm">
                          <span class="text-white">{Map.get(approval, :approver, "Unknown")}</span>
                          <span class="text-gray-400 ml-2">{Map.get(approval, :decision, "pending")}</span>
                        </div>
                      <% end %>
                    </div>
                  <% end %>
                </div>
                
    <!-- Stakeholders -->
                <div class="mb-6">
                  <h3 class="text-lg font-medium text-white mb-3">Stakeholders</h3>
                  <%= if @stakeholders == [] do %>
                    <p class="text-gray-400 text-sm">No stakeholders configured</p>
                  <% else %>
                    <div class="space-y-2">
                      <%= for stakeholder <- @stakeholders do %>
                        <div class="p-2 bg-gray-800 rounded text-sm flex justify-between items-center">
                          <span class="text-white">{Map.get(stakeholder, :name, "Unknown")}</span>
                          <button
                            phx-click="notify_stakeholder"
                            phx-value-stakeholder_id={Map.get(stakeholder, :id)}
                            class="px-2 py-1 bg-blue-600 text-white text-xs rounded hover:bg-blue-700"
                          >
                            Notify
                          </button>
                        </div>
                      <% end %>
                    </div>
                  <% end %>
                </div>
                
    <!-- Actions -->
                <div class="flex gap-3">
                  <button
                    phx-click="advance_stage"
                    phx-value-disclosure_id={Map.get(@selected_disclosure, :disclosure_id)}
                    class="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 text-sm"
                  >
                    Advance Stage
                  </button>
                </div>
              <% else %>
                <p class="text-gray-400 text-center py-12">Select a disclosure to view details</p>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
