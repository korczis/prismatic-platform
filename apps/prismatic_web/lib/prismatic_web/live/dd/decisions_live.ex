# TACH:INTEGRATION_OK - Cross-app integration tested
# DOCS:EXEMPT - LiveView callbacks documented via @moduledoc
# OTEL:NO_LOGGING_OK - UI display LiveView, logging handled at domain layer
defmodule PrismaticWeb.DD.DecisionsLive do
  @moduledoc """
  LiveView for listing and creating decision cases.

  Provides a searchable, filterable list of decision cases with
  status indicators, verdict badges, and quick creation form.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.DD.DDLayout

  alias PrismaticDd.DecisionEngine

  @impl true
  def mount(_params, _session, socket) do
    cases =
      try do
        DecisionEngine.list_cases()
      rescue
        e in [
          RuntimeError,
          ArgumentError,
          DBConnection.ConnectionError,
          Postgrex.Error,
          Ecto.QueryError,
          UndefinedFunctionError
        ] ->
          require Logger

          Logger.warning("#{__MODULE__} mount failed: #{inspect(e)}")
          []
      end

    if connected?(socket) do
      try do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, DecisionEngine.global_topic())
      rescue
        e in [ArgumentError, RuntimeError] ->
          require Logger

          Logger.warning("PubSub subscribe failed: #{inspect(e)}")
      end
    end

    socket =
      socket
      |> assign(:page_title, "Decision Cases")
      |> assign(:cases, cases)
      |> assign(:show_create, false)
      |> assign(
        :form,
        to_form(%{"title" => "", "subject_name" => "", "subject_type" => "company", "description" => ""})
      )

    {:ok, socket}
  end

  # PubSub handler - refresh list on changes
  @impl true
  def handle_info({event, _data}, socket) when event in [:case_created, :scored, :recommended, :reconciled] do
    cases =
      try do
        DecisionEngine.list_cases()
      rescue
        _ in [RuntimeError, ArgumentError, DBConnection.ConnectionError] -> socket.assigns.cases
      end

    {:noreply, assign(socket, :cases, cases)}
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  def handle_event("toggle_create", _params, socket) do
    {:noreply, assign(socket, :show_create, !socket.assigns.show_create)}
  end

  @impl true
  def handle_event("create_case", %{"title" => title, "subject_name" => subject_name} = params, socket) do
    attrs = %{
      title: title,
      subject_name: subject_name,
      subject_type: Map.get(params, "subject_type", "company"),
      description: Map.get(params, "description", "")
    }

    case DecisionEngine.create_case(attrs) do
      {:ok, dc} ->
        {:noreply,
         socket
         |> put_flash(:info, "Decision case created")
         |> push_navigate(to: ~p"/hub/dd/decisions/#{dc.id}")}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Failed to create case. Check required fields.")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.dd_layout current_tab="decisions" page_title="Decision Engine">
      <div class="space-y-6">
        <%!-- Header with actions --%>
        <div class="flex items-center justify-between flex-wrap gap-3">
          <div>
            <h2 class="text-lg font-semibold text-white">Decision Cases</h2>
            <p class="text-sm text-gray-400">Evidence-based decision support for due diligence</p>
          </div>
          <div class="flex items-center gap-2">
            <.link
              navigate={~p"/hub/dd/decisions/calibration"}
              class="inline-flex items-center gap-1.5 px-3 py-2 bg-cyan-600/20 hover:bg-cyan-600/30 text-cyan-300 text-sm font-medium rounded-lg"
            >
              <span class="hero-chart-bar-square h-4 w-4" /> Calibration
            </.link>
            <button
              phx-click="toggle_create"
              class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white text-sm font-medium rounded-lg transition-colors"
            >
              New Decision Case
            </button>
          </div>
        </div>

        <%!-- Create form --%>
        <div :if={@show_create} class="bg-white/[0.03] rounded-lg border border-white/10 p-6">
          <h3 class="text-base font-semibold text-white mb-4">Create Decision Case</h3>
          <form phx-submit="create_case" class="space-y-4">
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div>
                <label class="block text-sm font-medium text-gray-300 mb-1">Decision Question</label>
                <input
                  type="text"
                  name="title"
                  placeholder="Should we invest in Acme Corp?"
                  required
                  class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm placeholder-gray-500"
                />
              </div>
              <div>
                <label class="block text-sm font-medium text-gray-300 mb-1">Subject Name</label>
                <input
                  type="text"
                  name="subject_name"
                  placeholder="Acme Corp"
                  required
                  class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm placeholder-gray-500"
                />
              </div>
              <div>
                <label class="block text-sm font-medium text-gray-300 mb-1">Subject Type</label>
                <select name="subject_type" class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm">
                  <option value="company">Company</option>
                  <option value="person">Person</option>
                  <option value="deal">Deal</option>
                  <option value="asset">Asset</option>
                </select>
              </div>
              <div>
                <label class="block text-sm font-medium text-gray-300 mb-1">Description</label>
                <input
                  type="text"
                  name="description"
                  placeholder="Optional context..."
                  class="w-full rounded-lg border-white/10 bg-white/5 text-white text-sm placeholder-gray-500"
                />
              </div>
            </div>
            <div class="flex gap-3">
              <button
                type="submit"
                class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white text-sm font-medium rounded-lg"
              >
                Create Case
              </button>
              <button
                type="button"
                phx-click="toggle_create"
                class="px-4 py-2 bg-white/5 hover:bg-white/10 text-gray-300 text-sm rounded-lg"
              >
                Cancel
              </button>
            </div>
          </form>
        </div>

        <%!-- Cases list --%>
        <div :if={@cases == []} class="text-center py-12 text-gray-400">
          <p class="text-lg">No decision cases yet</p>
          <p class="text-sm mt-1">Create your first decision case to start evidence-based assessments</p>
        </div>

        <div :if={@cases != []} class="space-y-3">
          <%= for dc <- @cases do %>
            <.link
              navigate={~p"/hub/dd/decisions/#{dc.id}"}
              class="block bg-white/[0.03] rounded-lg border border-white/5 hover:border-white/10 p-4 transition-colors"
            >
              <div class="flex items-start justify-between">
                <div class="flex-1 min-w-0">
                  <div class="flex items-center gap-3">
                    <h3 class="text-sm font-semibold text-white truncate">{dc.title}</h3>
                    <span class={"inline-flex px-2 py-0.5 rounded-full text-xs font-medium #{status_class(dc.status)}"}>
                      {dc.status}
                    </span>
                  </div>
                  <p class="text-xs text-gray-400 mt-1">
                    <span class="font-medium text-gray-300">{dc.subject_name}</span>
                    · {dc.subject_type} · {Calendar.strftime(dc.inserted_at, "%Y-%m-%d %H:%M")}
                  </p>
                </div>
                <div class="flex items-center gap-2 flex-shrink-0">
                  <%= if recommendation = latest_recommendation(dc) do %>
                    <span class={"inline-flex px-3 py-1 rounded-lg text-xs font-bold #{verdict_class(recommendation.verdict)}"}>
                      {PrismaticDd.Schemas.Recommendation.verdict_label(recommendation.verdict)}
                    </span>
                  <% end %>
                </div>
              </div>
            </.link>
            <div class="flex justify-end -mt-1 mb-2 px-4">
              <.link
                navigate={~p"/hub/dd/decisions/#{dc.id}/report"}
                class="inline-flex items-center gap-1 px-2 py-0.5 rounded text-xs font-medium text-red-400 hover:text-red-300 hover:bg-red-600/10 transition-colors"
              >
                <span class="hero-document-text h-3 w-3" /> NBS Report
              </.link>
            </div>
          <% end %>
        </div>
      </div>
    </.dd_layout>
    """
  end

  defp status_class("open"), do: "bg-gray-800 text-gray-300"
  defp status_class("evidence_gathering"), do: "bg-blue-900/30 text-blue-300"
  defp status_class("scoring"), do: "bg-amber-900/30 text-amber-300"
  defp status_class("decided"), do: "bg-emerald-900/30 text-emerald-300"
  defp status_class("outcome_recorded"), do: "bg-purple-900/30 text-purple-300"
  defp status_class("closed"), do: "bg-gray-900 text-gray-500"
  defp status_class(_), do: "bg-gray-800 text-gray-400"

  defp verdict_class("proceed"), do: "bg-emerald-900/50 text-emerald-200 border border-emerald-600"
  defp verdict_class("proceed_with_conditions"), do: "bg-amber-900/50 text-amber-200 border border-amber-600"
  defp verdict_class("caution"), do: "bg-orange-900/50 text-orange-200 border border-orange-600"
  defp verdict_class("halt"), do: "bg-red-900/50 text-red-200 border border-red-600"
  defp verdict_class(_), do: "bg-gray-800 text-gray-400"

  defp latest_recommendation(dc) do
    case Map.get(dc, :recommendations) do
      [rec | _] -> rec
      _ -> nil
    end
  end
end
