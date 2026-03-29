# OTEL:NO_LOGGING_OK - UI display LiveView, telemetry emitted via PrismaticDd.Dataroom backend
defmodule PrismaticWeb.DD.Dataroom.QADetailLive do
  @moduledoc """
  DD Dataroom Q&A Detail - question with draft answers, evidence,
  risk notes, and approval controls.

  Route: /hub/dd/dataroom/:deal_id/qa/:question_id

  Human-in-the-loop: approval controls require explicit action.
  No answer can be sent without approval by a named reviewer.
  """

  use PrismaticWeb, :live_view

  alias PrismaticDd.Dataroom

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, :page_title, "Q&A Detail")}
  end

  @impl true
  def handle_params(%{"deal_id" => deal_id, "question_id" => question_id}, _uri, socket) do
    deal = Dataroom.get_deal(deal_id)
    question = Dataroom.get_question(question_id)

    if is_nil(deal) || is_nil(question) do
      {:noreply, push_navigate(socket, to: ~p"/hub/dd/dataroom")}
    else
      if connected?(socket) do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:dataroom:#{deal_id}")
      end

      {:noreply,
       socket
       |> assign(:deal, deal)
       |> assign(:question, question)
       |> assign(:page_title, "Q##{question.question_number}")
       |> assign(:show_draft_form, false)
       |> assign(:show_reject_form, false)
       |> assign(:rejection_target, nil)}
    end
  rescue
    e in [RuntimeError, ArgumentError, DBConnection.ConnectionError] ->
      Logger.warning("#{__MODULE__} handle_params failed: #{Exception.message(e)}")
      {:noreply, push_navigate(socket, to: ~p"/hub/dd/dataroom")}
  end

  @impl true
  def handle_event("toggle_draft_form", _params, socket) do
    {:noreply, assign(socket, :show_draft_form, !socket.assigns.show_draft_form)}
  end

  @impl true
  def handle_event("create_draft", params, socket) do
    question = socket.assigns.question

    evidence =
      case Map.get(params, "evidence_doc_titles", "") do
        "" -> []
        titles -> titles |> String.split(",") |> Enum.map(&%{"title" => String.trim(&1)})
      end

    attrs = %{
      question_id: question.id,
      answer_text: Map.get(params, "answer_text", ""),
      risk_notes: Map.get(params, "risk_notes", ""),
      verification_notes: Map.get(params, "verification_notes", ""),
      evidence_references: evidence,
      disclosure_warnings: parse_warnings(Map.get(params, "disclosure_warnings", "")),
      recommended_reviewer: Map.get(params, "recommended_reviewer", "")
    }

    case Dataroom.create_draft(attrs, actor: "seller_admin") do
      {:ok, _draft} ->
        question = Dataroom.get_question(question.id)

        {:noreply,
         socket
         |> assign(:question, question)
         |> assign(:show_draft_form, false)
         |> put_flash(:info, "Draft created")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("submit_for_review", %{"draft_id" => draft_id}, socket) do
    case Dataroom.get_draft(draft_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Draft not found")}

      draft ->
        case Dataroom.submit_for_review(draft, actor: "seller_admin") do
          {:ok, _} -> {:noreply, reload_question(socket)}
          {:error, reason} -> {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
        end
    end
  end

  @impl true
  def handle_event("approve_draft", %{"draft_id" => draft_id}, socket) do
    case Dataroom.get_draft(draft_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Draft not found")}

      draft ->
        case Dataroom.approve_draft(draft, actor: "seller_reviewer") do
          {:ok, _} ->
            {:noreply,
             socket
             |> reload_question()
             |> put_flash(:info, "Draft approved")}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed: #{inspect(reason)}")}
        end
    end
  end

  @impl true
  def handle_event("show_reject_form", %{"draft_id" => draft_id}, socket) do
    {:noreply, assign(socket, show_reject_form: true, rejection_target: draft_id)}
  end

  @impl true
  def handle_event("reject_draft", %{"reason" => reason}, socket) do
    draft_id = socket.assigns.rejection_target

    case Dataroom.get_draft(draft_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Draft not found")}

      draft ->
        case Dataroom.reject_draft(draft, reason, actor: "seller_reviewer") do
          {:ok, _} ->
            {:noreply,
             socket
             |> assign(:show_reject_form, false)
             |> reload_question()
             |> put_flash(:info, "Draft rejected")}

          {:error, err} ->
            {:noreply, put_flash(socket, :error, "Failed: #{inspect(err)}")}
        end
    end
  end

  @impl true
  def handle_event("cancel_reject", _params, socket) do
    {:noreply, assign(socket, show_reject_form: false, rejection_target: nil)}
  end

  @impl true
  def handle_info({:question_updated, _}, socket), do: {:noreply, reload_question(socket)}
  def handle_info({:draft_created, _}, socket), do: {:noreply, reload_question(socket)}
  def handle_info({:draft_approved, _}, socket), do: {:noreply, reload_question(socket)}
  def handle_info({:draft_rejected, _}, socket), do: {:noreply, reload_question(socket)}
  def handle_info(_msg, socket), do: {:noreply, socket}

  defp reload_question(socket) do
    question = Dataroom.get_question(socket.assigns.question.id)
    assign(socket, :question, question)
  end

  defp parse_warnings(""), do: []
  defp parse_warnings(str), do: str |> String.split(",") |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 max-w-5xl mx-auto">
      <%!-- Breadcrumb --%>
      <div class="flex items-center gap-2 mb-4 text-sm">
        <.link navigate={~p"/hub/dd/dataroom"} class="text-blue-600 hover:underline dark:text-blue-400">Dataroom</.link>
        <span class="text-gray-400">/</span>
        <.link navigate={~p"/hub/dd/dataroom/#{@deal.id}"} class="text-blue-600 hover:underline dark:text-blue-400">
          {@deal.name}
        </.link>
        <span class="text-gray-400">/</span>
        <.link navigate={~p"/hub/dd/dataroom/#{@deal.id}/qa"} class="text-blue-600 hover:underline dark:text-blue-400">
          Q&A
        </.link>
        <span class="text-gray-400">/</span>
        <span class="text-gray-500 dark:text-gray-400">Q#{@question.question_number}</span>
      </div>

      <%!-- Question --%>
      <div class="p-6 mb-6 bg-white border border-gray-200 rounded-lg dark:bg-gray-800 dark:border-gray-700">
        <div class="flex items-center gap-2 mb-3">
          <span class="text-lg font-bold text-gray-900 dark:text-white">Q#{@question.question_number}</span>
          <span class={"px-2 py-0.5 text-xs font-medium rounded " <> priority_class(@question.priority)}>
            {@question.priority}
          </span>
          <span class="px-2 py-0.5 text-xs font-medium rounded bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-300 capitalize">
            {@question.category}
          </span>
          <span class={"px-2 py-0.5 text-xs font-medium rounded " <> q_status_class(@question.status)}>
            {String.replace(@question.status, "_", " ")}
          </span>
        </div>
        <p class="text-gray-900 dark:text-white whitespace-pre-wrap">{@question.question_text}</p>
        <div class="flex items-center gap-4 mt-3 text-xs text-gray-400">
          <span>Source: {@question.source}</span>
          <%= if @question.assigned_to do %>
            <span>Assigned: {@question.assigned_to}</span>
          <% end %>
          <%= if @question.due_date do %>
            <span>Due: {@question.due_date}</span>
          <% end %>
        </div>
      </div>

      <%!-- Answer Drafts --%>
      <div class="flex items-center justify-between mb-4">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white">Answer Drafts</h2>
        <button
          phx-click="toggle_draft_form"
          class="px-3 py-1.5 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800"
        >
          New Draft
        </button>
      </div>

      <%= if @show_draft_form do %>
        <div class="p-6 mb-6 bg-white border border-gray-200 rounded-lg shadow dark:bg-gray-800 dark:border-gray-700">
          <h3 class="mb-4 text-md font-semibold text-gray-900 dark:text-white">Create Answer Draft</h3>
          <form phx-submit="create_draft" class="space-y-4">
            <div>
              <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">Answer Text *</label>
              <textarea
                name="answer_text"
                rows="4"
                required
                class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              ></textarea>
            </div>
            <div class="grid grid-cols-2 gap-4">
              <div>
                <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">Risk Notes</label>
                <textarea
                  name="risk_notes"
                  rows="2"
                  class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                  placeholder="Internal risk assessment..."
                ></textarea>
              </div>
              <div>
                <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">Verification Notes</label>
                <textarea
                  name="verification_notes"
                  rows="2"
                  class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                  placeholder="Items to verify before sending..."
                ></textarea>
              </div>
            </div>
            <div class="grid grid-cols-2 gap-4">
              <div>
                <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
                  Evidence Documents (comma-separated titles)
                </label>
                <input
                  type="text"
                  name="evidence_doc_titles"
                  class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                />
              </div>
              <div>
                <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">Recommended Reviewer</label>
                <input
                  type="text"
                  name="recommended_reviewer"
                  class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                />
              </div>
            </div>
            <div>
              <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
                Disclosure Warnings (comma-separated)
              </label>
              <input
                type="text"
                name="disclosure_warnings"
                class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                placeholder="May imply revenue trend, Reveals customer count..."
              />
            </div>
            <div class="flex gap-2">
              <button
                type="submit"
                class="px-4 py-2 text-sm font-medium text-white bg-green-700 rounded-lg hover:bg-green-800"
              >
                Create Draft
              </button>
              <button
                type="button"
                phx-click="toggle_draft_form"
                class="px-4 py-2 text-sm font-medium text-gray-900 bg-white border border-gray-200 rounded-lg hover:bg-gray-100 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-600"
              >
                Cancel
              </button>
            </div>
          </form>
        </div>
      <% end %>

      <%!-- Rejection form --%>
      <%= if @show_reject_form do %>
        <div class="p-4 mb-4 bg-red-50 border border-red-200 rounded-lg dark:bg-red-900/20 dark:border-red-800">
          <form phx-submit="reject_draft" class="space-y-3">
            <label class="block text-sm font-medium text-red-800 dark:text-red-300">Rejection Reason</label>
            <textarea
              name="reason"
              rows="2"
              required
              class="bg-white border border-red-300 text-red-900 text-sm rounded-lg block w-full p-2.5 dark:bg-gray-700 dark:border-red-600 dark:text-white"
            ></textarea>
            <div class="flex gap-2">
              <button
                type="submit"
                class="px-3 py-1.5 text-sm font-medium text-white bg-red-700 rounded-lg hover:bg-red-800"
              >
                Reject
              </button>
              <button
                type="button"
                phx-click="cancel_reject"
                class="px-3 py-1.5 text-sm font-medium text-gray-700 bg-white border border-gray-200 rounded-lg hover:bg-gray-100 dark:bg-gray-800 dark:text-gray-400"
              >
                Cancel
              </button>
            </div>
          </form>
        </div>
      <% end %>

      <%!-- Draft List --%>
      <div class="space-y-4">
        <%= for draft <- Map.get(@question, :answer_drafts, []) do %>
          <div class={"p-5 border rounded-lg " <> draft_border_class(draft.approval_status)}>
            <div class="flex items-center justify-between mb-3">
              <div class="flex items-center gap-2">
                <span class="text-sm font-medium text-gray-500 dark:text-gray-400">v{draft.version}</span>
                <span class={"px-2 py-0.5 text-xs font-medium rounded " <> approval_class(draft.approval_status)}>
                  {String.replace(draft.approval_status, "_", " ")}
                </span>
              </div>
              <span class="text-xs text-gray-400">{Calendar.strftime(draft.inserted_at, "%Y-%m-%d %H:%M")}</span>
            </div>

            <%!-- Answer --%>
            <div class="mb-3">
              <p class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-1">Proposed Answer</p>
              <p class="text-sm text-gray-900 dark:text-white whitespace-pre-wrap bg-gray-50 dark:bg-gray-900 p-3 rounded">
                {draft.answer_text}
              </p>
            </div>

            <%!-- Evidence --%>
            <%= if draft.evidence_references != [] do %>
              <div class="mb-3">
                <p class="text-sm font-medium text-gray-500 dark:text-gray-400 mb-1">Evidence</p>
                <div class="flex flex-wrap gap-1">
                  <%= for ref <- draft.evidence_references do %>
                    <span class="px-2 py-0.5 text-xs bg-blue-50 text-blue-700 rounded dark:bg-blue-900/30 dark:text-blue-300">
                      {Map.get(ref, "title", "ref")}
                    </span>
                  <% end %>
                </div>
              </div>
            <% end %>

            <%!-- Risk / Warnings --%>
            <div class="grid grid-cols-2 gap-3 mb-3">
              <%= if draft.risk_notes && draft.risk_notes != "" do %>
                <div class="p-2 bg-red-50 rounded dark:bg-red-900/20">
                  <p class="text-xs font-medium text-red-700 dark:text-red-300 mb-1">Risk Notes</p>
                  <p class="text-xs text-red-600 dark:text-red-400">{draft.risk_notes}</p>
                </div>
              <% end %>
              <%= if draft.verification_notes && draft.verification_notes != "" do %>
                <div class="p-2 bg-yellow-50 rounded dark:bg-yellow-900/20">
                  <p class="text-xs font-medium text-yellow-700 dark:text-yellow-300 mb-1">Verify Before Sending</p>
                  <p class="text-xs text-yellow-600 dark:text-yellow-400">{draft.verification_notes}</p>
                </div>
              <% end %>
            </div>

            <%= if draft.disclosure_warnings != [] do %>
              <div class="mb-3 p-2 bg-orange-50 rounded dark:bg-orange-900/20">
                <p class="text-xs font-medium text-orange-700 dark:text-orange-300 mb-1">Disclosure Warnings</p>
                <ul class="text-xs text-orange-600 dark:text-orange-400 list-disc list-inside">
                  <%= for w <- draft.disclosure_warnings do %>
                    <li>{w}</li>
                  <% end %>
                </ul>
              </div>
            <% end %>

            <%!-- Rejection info --%>
            <%= if draft.rejection_reason && draft.rejection_reason != "" do %>
              <div class="mb-3 p-2 bg-red-50 rounded dark:bg-red-900/20">
                <p class="text-xs font-medium text-red-700 dark:text-red-300 mb-1">Rejection Reason</p>
                <p class="text-xs text-red-600 dark:text-red-400">{draft.rejection_reason}</p>
              </div>
            <% end %>

            <%!-- Approval info --%>
            <%= if draft.approved_by do %>
              <div class="mb-3 text-xs text-green-600 dark:text-green-400">
                Approved by <span class="font-medium">{draft.approved_by}</span>
                <%= if draft.approved_at do %>
                  at {Calendar.strftime(draft.approved_at, "%Y-%m-%d %H:%M")}
                <% end %>
              </div>
            <% end %>

            <%!-- Action Buttons --%>
            <div class="flex gap-2 mt-3">
              <%= if draft.approval_status == "draft" do %>
                <button
                  phx-click="submit_for_review"
                  phx-value-draft_id={draft.id}
                  class="px-3 py-1.5 text-xs font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800"
                >
                  Submit for Review
                </button>
              <% end %>
              <%= if draft.approval_status == "under_review" do %>
                <button
                  phx-click="approve_draft"
                  phx-value-draft_id={draft.id}
                  class="px-3 py-1.5 text-xs font-medium text-white bg-green-700 rounded-lg hover:bg-green-800"
                >
                  Approve
                </button>
                <button
                  phx-click="show_reject_form"
                  phx-value-draft_id={draft.id}
                  class="px-3 py-1.5 text-xs font-medium text-white bg-red-700 rounded-lg hover:bg-red-800"
                >
                  Reject
                </button>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>

      <%= if Map.get(@question, :answer_drafts, []) == [] do %>
        <div class="p-8 text-center text-gray-400 border border-dashed border-gray-300 rounded-lg dark:border-gray-600">
          No answer drafts yet. Create one to start the review process.
        </div>
      <% end %>
    </div>
    """
  end

  defp priority_class("critical"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp priority_class("high"), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp priority_class("medium"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp priority_class(_), do: "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-300"

  defp q_status_class("new"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp q_status_class("in_progress"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp q_status_class("draft_ready"), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
  defp q_status_class("under_review"), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp q_status_class("approved"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp q_status_class("sent"), do: "bg-emerald-100 text-emerald-800 dark:bg-emerald-900 dark:text-emerald-300"
  defp q_status_class(_), do: "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-300"

  defp approval_class("draft"), do: "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-300"
  defp approval_class("under_review"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp approval_class("approved"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp approval_class("rejected"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp approval_class("revision_requested"), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"
  defp approval_class(_), do: "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-300"

  defp draft_border_class("approved"), do: "border-green-200 bg-green-50/30 dark:bg-green-900/10 dark:border-green-800"
  defp draft_border_class("rejected"), do: "border-red-200 bg-red-50/30 dark:bg-red-900/10 dark:border-red-800"

  defp draft_border_class("under_review"),
    do: "border-yellow-200 bg-yellow-50/30 dark:bg-yellow-900/10 dark:border-yellow-800"

  defp draft_border_class(_), do: "border-gray-200 bg-white dark:bg-gray-800 dark:border-gray-700"
end
