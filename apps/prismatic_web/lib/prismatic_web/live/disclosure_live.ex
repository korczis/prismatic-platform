defmodule PrismaticWeb.DisclosureLive do
  @moduledoc """
  Disclosure Workflow Live - Multi-stage legal disclosure management.

  Features:
  - Multi-stage workflow visualization
  - Approval workflow interface
  - Redaction management tools
  - Stakeholder notification tracking
  - Public release preparation
  - Compliance verification

  Integrates with:
  - Prismatic.Legal.Disclosure
  - Prismatic.Evidence.Vault
  - Prismatic.Compliance
  """

  use PrismaticWeb, :live_view

  require Logger

  @stages [:preparation, :legal_review, :redaction, :approval, :publication]
  @stage_names %{
    preparation: "Preparation",
    legal_review: "Legal Review",
    redaction: "Redaction",
    approval: "Approval",
    publication: "Publication"
  }

  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Disclosure Workflow")
      |> assign(:disclosures, [])
      |> assign(:selected_disclosure, nil)
      |> assign(:current_stage, nil)
      |> assign(:workflow_steps, [])
      |> assign(:pending_approvals, [])
      |> assign(:redactions, [])
      |> assign(:stakeholders, [])
      |> assign(:filter_status, "all")

    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "disclosure:updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "disclosure:approvals")
    end

    {:ok, socket}
  end

  def handle_params(%{"id" => disclosure_id} = params, _uri, socket) do
    socket =
      socket
      |> load_disclosure(disclosure_id)
      |> apply_filters(params)

    {:noreply, socket}
  end

  def handle_params(params, _uri, socket) do
    socket =
      socket
      |> load_disclosures()
      |> apply_filters(params)

    {:noreply, socket}
  end

  # Real-time event handlers
  def handle_info({:disclosure_updated, disclosure}, socket) do
    socket =
      socket
      |> update_disclosure_list(disclosure)
      |> put_flash(:info, "Disclosure updated")

    {:noreply, socket}
  end

  def handle_info({:approval_received, approval}, socket) do
    socket =
      socket
      |> add_approval(approval)
      |> put_flash(:info, "Approval received from #{approval.approver}")

    {:noreply, socket}
  end

  def handle_info(msg, socket) do
    Logger.debug("DisclosureLive received unhandled message: #{inspect(msg)}")
    {:noreply, socket}
  end

  # Event handlers
  def handle_event("create_disclosure", %{"investigation_id" => inv_id}, socket) do
    case create_new_disclosure(inv_id) do
      {:ok, disclosure} ->
        socket =
          socket
          |> put_flash(:info, "Disclosure workflow started")
          |> push_navigate(to: ~p"/disclosure/#{disclosure.id}")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create disclosure: #{inspect(reason)}")}
    end
  end

  def handle_event("advance_stage", %{"disclosure_id" => disc_id}, socket) do
    case advance_to_next_stage(disc_id) do
      {:ok, updated_disclosure} ->
        socket =
          socket
          |> assign(:selected_disclosure, updated_disclosure)
          |> put_flash(:info, "Advanced to #{stage_name(updated_disclosure.current_stage)}")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Cannot advance: #{inspect(reason)}")}
    end
  end

  def handle_event("submit_approval", %{"disclosure_id" => disc_id, "decision" => decision}, socket) do
    approver =
      case socket.assigns[:current_user] do
        %{email: email} -> email
        _ -> "unknown"
      end

    case submit_approval_decision(disc_id, decision, approver) do
      {:ok, _approval} ->
        socket =
          socket
          |> put_flash(:info, "Approval #{decision} recorded")
          |> reload_disclosure(disc_id)

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Approval failed: #{inspect(reason)}")}
    end
  end

  def handle_event("add_redaction", params, socket) do
    disc_id = socket.assigns.selected_disclosure.id

    redaction = %{
      document_id: params["document_id"],
      location: params["location"],
      reason: params["reason"],
      created_by:
        case socket.assigns[:current_user] do
          %{email: email} -> email
          _ -> "unknown"
        end,
      created_at: DateTime.utc_now()
    }

    case add_redaction_to_disclosure(disc_id, redaction) do
      {:ok, _} ->
        socket =
          socket
          |> put_flash(:info, "Redaction added")
          |> reload_disclosure(disc_id)

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to add redaction: #{inspect(reason)}")}
    end
  end

  def handle_event("notify_stakeholder", %{"stakeholder_id" => stakeholder_id}, socket) do
    disc_id = socket.assigns.selected_disclosure.id

    case send_stakeholder_notification(disc_id, stakeholder_id) do
      {:ok, _} ->
        {:noreply, put_flash(socket, :info, "Stakeholder notified")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Notification failed: #{inspect(reason)}")}
    end
  end

  def handle_event("publish_disclosure", %{"disclosure_id" => disc_id}, socket) do
    case publish_disclosure(disc_id) do
      {:ok, published} ->
        socket =
          socket
          |> assign(:selected_disclosure, published)
          |> put_flash(:info, "Disclosure published successfully")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Publication failed: #{inspect(reason)}")}
    end
  end

  def handle_event("filter_status", %{"status" => status}, socket) do
    socket =
      socket
      |> assign(:filter_status, status)
      |> load_disclosures()

    {:noreply, socket}
  end

  # Private functions
  defp load_disclosures(socket) do
    disclosures =
      list_all_disclosures()
      |> filter_by_status(socket.assigns.filter_status)
      |> Enum.sort_by(& &1.updated_at, {:desc, DateTime})

    assign(socket, :disclosures, disclosures)
  end

  defp load_disclosure(socket, disc_id) do
    case get_disclosure_details(disc_id) do
      {:ok, disclosure} ->
        socket
        |> assign(:selected_disclosure, disclosure)
        |> assign(:current_stage, disclosure.current_stage)
        |> assign(:workflow_steps, build_workflow_steps(disclosure))
        |> assign(:pending_approvals, get_pending_approvals(disc_id))
        |> assign(:redactions, get_disclosure_redactions(disc_id))
        |> assign(:stakeholders, get_disclosure_stakeholders(disc_id))

      {:error, _} ->
        socket
        |> put_flash(:error, "Disclosure not found")
        |> assign(:selected_disclosure, nil)
    end
  end

  defp reload_disclosure(socket, disc_id) do
    load_disclosure(socket, disc_id)
  end

  defp apply_filters(socket, params) do
    assign(socket, :filter_status, Map.get(params, "status", "all"))
  end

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

  defp filter_by_status(disclosures, "all"), do: disclosures
  defp filter_by_status(disclosures, status), do: Enum.filter(disclosures, &(&1.status == status))

  defp build_workflow_steps(disclosure) do
    Enum.map(@stages, fn stage ->
      %{
        stage: stage,
        name: @stage_names[stage],
        completed: is_stage_completed?(disclosure, stage),
        current: disclosure.current_stage == stage
      }
    end)
  end

  defp is_stage_completed?(disclosure, stage) do
    stage_index = Enum.find_index(@stages, &(&1 == stage))
    current_index = Enum.find_index(@stages, &(&1 == disclosure.current_stage))
    stage_index < current_index
  end

  defp stage_name(stage), do: @stage_names[stage] || to_string(stage)

  # Placeholder functions - integrate with actual Disclosure API
  defp list_all_disclosures, do: []
  defp get_disclosure_details(_disc_id), do: {:error, :not_implemented}
  defp get_pending_approvals(_disc_id), do: []
  defp get_disclosure_redactions(_disc_id), do: []
  defp get_disclosure_stakeholders(_disc_id), do: []
  defp create_new_disclosure(_inv_id), do: {:error, :not_implemented}
  defp advance_to_next_stage(_disc_id), do: {:error, :not_implemented}
  defp submit_approval_decision(_disc_id, _decision, _approver), do: {:error, :not_implemented}
  defp add_redaction_to_disclosure(_disc_id, _redaction), do: {:error, :not_implemented}
  defp send_stakeholder_notification(_disc_id, _stakeholder_id), do: {:error, :not_implemented}
  defp publish_disclosure(_disc_id), do: {:error, :not_implemented}
end
