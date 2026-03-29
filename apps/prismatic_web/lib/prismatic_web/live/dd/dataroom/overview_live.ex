# OTEL:NO_LOGGING_OK - UI display LiveView, telemetry emitted via PrismaticDd.Dataroom backend
defmodule PrismaticWeb.DD.Dataroom.OverviewLive do
  @moduledoc """
  DD Dataroom Overview - lists all deals with summary metrics.

  Route: /hub/dd/dataroom
  """

  use PrismaticWeb, :live_view

  alias PrismaticDd.Dataroom

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    deals = Dataroom.list_deals()

    deal_summaries =
      Enum.map(deals, fn deal ->
        stats = Dataroom.deal_stats(deal.id)
        Map.put(deal, :stats, stats)
      end)

    socket =
      socket
      |> assign(:page_title, "DD Dataroom")
      |> assign(:deals, deal_summaries)
      |> assign(:show_create_form, false)
      |> assign(:form, to_form(%{"name" => "", "code_name" => "", "target_entity_name" => "", "description" => ""}))

    {:ok, socket}
  rescue
    e in [RuntimeError, ArgumentError, ErlangError, KeyError, FunctionClauseError, DBConnection.ConnectionError] ->
      Logger.warning("#{__MODULE__} mount failed: #{Exception.message(e)}")

      {:ok,
       socket
       |> assign(:page_title, "DD Dataroom")
       |> assign(:deals, [])
       |> assign(:show_create_form, false)
       |> assign(:form, to_form(%{}))}
  end

  @impl true
  def handle_event("toggle_create_form", _params, socket) do
    {:noreply, assign(socket, :show_create_form, !socket.assigns.show_create_form)}
  end

  @impl true
  def handle_event("create_deal", %{"name" => name} = params, socket) do
    attrs = %{
      name: name,
      code_name: Map.get(params, "code_name", ""),
      target_entity_name: Map.get(params, "target_entity_name", ""),
      description: Map.get(params, "description", "")
    }

    case Dataroom.setup_deal(attrs, actor: "seller_admin") do
      {:ok, _deal, _docs} ->
        deals = reload_deals()

        {:noreply,
         socket
         |> put_flash(:info, "Deal created with standard checklist")
         |> assign(:deals, deals)
         |> assign(:show_create_form, false)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create deal: #{inspect(reason)}")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 max-w-7xl mx-auto">
      <div class="flex items-center justify-between mb-6">
        <div>
          <h1 class="text-2xl font-bold text-gray-900 dark:text-white">DD Dataroom</h1>
          <p class="text-sm text-gray-500 dark:text-gray-400">Seller-side due diligence management</p>
        </div>
        <button
          phx-click="toggle_create_form"
          class="px-4 py-2 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
        >
          New Deal
        </button>
      </div>

      <%= if @show_create_form do %>
        <div class="p-6 mb-6 bg-white border border-gray-200 rounded-lg shadow dark:bg-gray-800 dark:border-gray-700">
          <h2 class="mb-4 text-lg font-semibold text-gray-900 dark:text-white">Create New Deal</h2>
          <form phx-submit="create_deal" class="space-y-4">
            <div class="grid grid-cols-1 gap-4 md:grid-cols-2">
              <div>
                <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">Deal Name *</label>
                <input
                  type="text"
                  name="name"
                  required
                  class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                />
              </div>
              <div>
                <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">Code Name</label>
                <input
                  type="text"
                  name="code_name"
                  class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                />
              </div>
              <div>
                <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">Target Entity</label>
                <input
                  type="text"
                  name="target_entity_name"
                  class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                />
              </div>
              <div>
                <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">Description</label>
                <input
                  type="text"
                  name="description"
                  class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                />
              </div>
            </div>
            <div class="flex gap-2">
              <button
                type="submit"
                class="px-4 py-2 text-sm font-medium text-white bg-green-700 rounded-lg hover:bg-green-800 focus:ring-4 focus:ring-green-300"
              >
                Create with Standard Checklist
              </button>
              <button
                type="button"
                phx-click="toggle_create_form"
                class="px-4 py-2 text-sm font-medium text-gray-900 bg-white border border-gray-200 rounded-lg hover:bg-gray-100 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-600 dark:hover:bg-gray-700"
              >
                Cancel
              </button>
            </div>
          </form>
        </div>
      <% end %>

      <%= if @deals == [] do %>
        <div class="p-8 text-center bg-white border border-gray-200 rounded-lg dark:bg-gray-800 dark:border-gray-700">
          <p class="text-gray-500 dark:text-gray-400">No deals yet. Create your first deal to get started.</p>
        </div>
      <% else %>
        <div class="grid grid-cols-1 gap-4 md:grid-cols-2 lg:grid-cols-3">
          <%= for deal <- @deals do %>
            <.link
              navigate={~p"/hub/dd/dataroom/#{deal.id}"}
              class="block p-6 bg-white border border-gray-200 rounded-lg shadow hover:bg-gray-50 dark:bg-gray-800 dark:border-gray-700 dark:hover:bg-gray-700"
            >
              <div class="flex items-center justify-between mb-3">
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white truncate">{deal.name}</h3>
                <span class={"px-2.5 py-0.5 text-xs font-medium rounded " <> phase_badge_class(deal.phase)}>
                  {deal.phase}
                </span>
              </div>
              <%= if deal.target_entity_name do %>
                <p class="mb-2 text-sm text-gray-600 dark:text-gray-400">Target: {deal.target_entity_name}</p>
              <% end %>
              <div class="grid grid-cols-2 gap-2 mt-3">
                <div class="p-2 bg-gray-50 rounded dark:bg-gray-900">
                  <p class="text-xs text-gray-500 dark:text-gray-400">Documents</p>
                  <p class="text-sm font-medium text-gray-900 dark:text-white">
                    {Map.get(deal.stats, :documents, %{}) |> Map.get(:complete, 0)}/{Map.get(deal.stats, :documents, %{})
                    |> Map.get(:total, 0)}
                  </p>
                </div>
                <div class="p-2 bg-gray-50 rounded dark:bg-gray-900">
                  <p class="text-xs text-gray-500 dark:text-gray-400">Q&A</p>
                  <p class="text-sm font-medium text-gray-900 dark:text-white">
                    {Map.get(deal.stats, :questions, %{}) |> Map.get(:answered, 0)}/{Map.get(deal.stats, :questions, %{})
                    |> Map.get(:total, 0)}
                  </p>
                </div>
              </div>
              <div class="flex items-center justify-between mt-3">
                <span class={"px-2 py-0.5 text-xs font-medium rounded " <> status_badge_class(deal.status)}>
                  {deal.status}
                </span>
                <span class="text-xs text-gray-400">{Calendar.strftime(deal.updated_at, "%Y-%m-%d %H:%M")}</span>
              </div>
            </.link>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp reload_deals do
    deals = Dataroom.list_deals()
    Enum.map(deals, fn deal -> Map.put(deal, :stats, Dataroom.deal_stats(deal.id)) end)
  end

  defp phase_badge_class(phase) do
    case phase do
      "preparation" -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
      "dataroom_live" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
      "qa_active" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      "negotiation" -> "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
      "signing" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      "closing" -> "bg-emerald-100 text-emerald-800 dark:bg-emerald-900 dark:text-emerald-300"
      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end

  defp status_badge_class(status) do
    case status do
      "active" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      "paused" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      "completed" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
      "cancelled" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end
end
