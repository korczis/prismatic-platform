defmodule PrismaticWeb.CzechRegistriesLive do
  @moduledoc """
  LiveView for direct access to Czech registry systems.

  Provides tab-based interface for searching:
  - ARES (Business Registry)
  - Justice.cz (Public Register, or.justice.cz)
  - ČÚZK (Property/Land Registry)
  - Unified (All registries combined)

  Real-time search with live results display using Flowbite components.
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Registries.AresClient
  alias Prismatic.Registries.CuzkClient
  alias Prismatic.Registries.CzechRegistryClient
  alias Prismatic.Registries.JusticeClient

  require Logger

  @impl true
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:active_tab, "ares")
     |> assign(:search_query, "")
     |> assign(:results, nil)
     |> assign(:loading, false)
     |> assign(:error, nil)
     |> assign(:page_title, "Czech Registry Search")}
  end

  @impl true
  @spec handle_params(map(), String.t(), Socket.t()) ::
          {:noreply, Socket.t()}
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"registry" => registry}, _uri, socket) when registry in ~w(ares justice cuzk unified) do
    {:noreply, assign(socket, :active_tab, registry)}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) ::
          {:noreply, Socket.t()}
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) when tab in ~w(ares justice cuzk unified) do
    {:noreply,
     socket
     |> assign(:active_tab, tab)
     |> assign(:results, nil)
     |> assign(:error, nil)
     |> push_patch(to: ~p"/czech-registries/#{tab}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) when byte_size(query) > 0 do
    socket =
      socket
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:search_query, query)

    # Perform search asynchronously
    send(self(), {:perform_search, socket.assigns.active_tab, query})

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", _params, socket) do
    {:noreply, assign(socket, :error, "Please enter a search query")}
  end

  @impl true
  @spec handle_info({:perform_search, String.t(), String.t()}, Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_info({:perform_search, "ares", query}, socket) do
    Logger.info("Searching ARES for: #{query}")

    case search_ares(query) do
      {:ok, results} ->
        {:noreply,
         socket
         |> assign(:results, results)
         |> assign(:loading, false)}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:error, format_error(reason))
         |> assign(:loading, false)}
    end
  end

  def handle_info({:perform_search, "justice", query}, socket) do
    Logger.info("Searching Justice.cz for: #{query}")

    case search_justice(query) do
      {:ok, results} ->
        {:noreply,
         socket
         |> assign(:results, results)
         |> assign(:loading, false)}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:error, format_error(reason))
         |> assign(:loading, false)}
    end
  end

  def handle_info({:perform_search, "cuzk", query}, socket) do
    Logger.info("Searching ČÚZK for: #{query}")

    case search_cuzk(query) do
      {:ok, results} ->
        {:noreply,
         socket
         |> assign(:results, results)
         |> assign(:loading, false)}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:error, format_error(reason))
         |> assign(:loading, false)}
    end
  end

  def handle_info({:perform_search, "unified", query}, socket) do
    Logger.info("Performing unified search for: #{query}")

    case search_unified(query) do
      {:ok, results} ->
        {:noreply,
         socket
         |> assign(:results, results)
         |> assign(:loading, false)}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:error, format_error(reason))
         |> assign(:loading, false)}
    end
  end

  # Private helper functions

  @spec search_ares(String.t()) :: {:ok, list(map())} | {:error, term()}
  defp search_ares(query) do
    # Check if query is IČO (8 digits) or company name
    if Regex.match?(~r/^\d{8}$/, query) do
      query
      |> AresClient.get_by_ico()
      |> case do
        {:ok, company} -> {:ok, [company]}
        error -> error
      end
    else
      AresClient.search_by_name(query)
    end
  end

  @spec search_justice(String.t()) :: {:ok, list(map())} | {:error, term()}
  defp search_justice(query) do
    # Check if query is IČO (8 digits) for detailed lookup
    if Regex.match?(~r/^\d{8}$/, query) do
      query
      |> JusticeClient.get_commercial_details()
      |> case do
        {:ok, details} -> {:ok, [details]}
        error -> error
      end
    else
      JusticeClient.search_commercial_register(query)
    end
  end

  # ČÚZK has no public owner search: CuzkClient.search_by_owner/1 answers
  # {:error, :not_publicly_searchable} without a request (GitLab #2094), so
  # the tab asks the address search only.
  @spec search_cuzk(String.t()) :: {:ok, list(map())} | {:error, term()}
  defp search_cuzk(query) do
    parts = String.split(query, [",", " "], trim: true)

    case parts do
      [street | rest] ->
        city = Enum.find(rest, fn part -> String.length(part) > 2 end) || "Brno"
        CuzkClient.search_by_address(street, city)

      _ ->
        {:ok, []}
    end
  end

  @spec search_unified(String.t()) :: {:ok, map()} | {:error, term()}
  defp search_unified(query) do
    CzechRegistryClient.comprehensive_search(query)
  end

  @spec format_error(term()) :: String.t()
  defp format_error(:not_found), do: "No results found"
  defp format_error({:api_error, status}), do: "Registry API error (HTTP #{status})"
  defp format_error({:request_failed, _reason}), do: "Registry request failed - please try again"
  defp format_error({:parse_error, _reason}), do: "Failed to parse registry response"
  defp format_error(_), do: "An unexpected error occurred"

  # Template helper functions

  @spec normalize_results(term()) :: list(map())
  def normalize_results(results) when is_list(results), do: results
  @spec normalize_results(term()) :: term()
  def normalize_results(results) when is_map(results), do: [results]
  def normalize_results(_), do: []

  @spec results_count(term()) :: non_neg_integer()
  def results_count(results) when is_list(results), do: length(results)
  @spec results_count(term()) :: term()
  def results_count(results) when is_map(results), do: 1
  def results_count(_), do: 0

  # Result rendering components

  attr :results, :any, required: true

  @spec ares_results(term()) :: term()
  def ares_results(assigns) do
    assigns = assign(assigns, :normalized, normalize_results(assigns.results))

    ~H"""
    <div class="space-y-4">
      <h2 class="text-xl font-semibold text-white mb-4">
        ARES Results ({length(@normalized)} found)
      </h2>
      <%= for company <- @normalized do %>
        <div class="bg-white/5 rounded-lg shadow-sm border border-white/5 p-6">
          <div class="flex items-start justify-between">
            <div class="flex-1">
              <h3 class="text-lg font-medium text-white">
                {Map.get(company, :name) || Map.get(company, "name", "N/A")}
              </h3>
              <dl class="mt-4 grid grid-cols-1 gap-x-4 gap-y-4 lg:grid-cols-2">
                <%= if Map.get(company, :ico) || Map.get(company, "ico") do %>
                  <div>
                    <dt class="text-sm font-medium text-gray-400">IČO</dt>
                    <dd class="mt-1 text-sm text-white">
                      {Map.get(company, :ico) || Map.get(company, "ico")}
                    </dd>
                  </div>
                <% end %>
                <%= if Map.get(company, :dic) || Map.get(company, "dic") do %>
                  <div>
                    <dt class="text-sm font-medium text-gray-400">DIČ</dt>
                    <dd class="mt-1 text-sm text-white">
                      {Map.get(company, :dic) || Map.get(company, "dic")}
                    </dd>
                  </div>
                <% end %>
              </dl>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  attr :results, :any, required: true

  @spec justice_results(term()) :: term()
  def justice_results(assigns) do
    assigns = assign(assigns, :normalized, normalize_results(assigns.results))

    ~H"""
    <div class="space-y-4">
      <h2 class="text-xl font-semibold text-white mb-4">
        Justice.cz Results ({length(@normalized)} found)
      </h2>
      <%= for entry <- @normalized do %>
        <div class="bg-white/5 rounded-lg shadow-sm border border-white/5 p-6">
          <h3 class="text-lg font-medium text-white">
            {Map.get(entry, :name) || Map.get(entry, "name", "N/A")}
          </h3>
          <dl class="mt-4 grid grid-cols-1 gap-x-4 gap-y-4 lg:grid-cols-2">
            <%= if Map.get(entry, :ico) || Map.get(entry, "ico") do %>
              <div>
                <dt class="text-sm font-medium text-gray-400">IČO</dt>
                <dd class="mt-1 text-sm text-white">
                  {Map.get(entry, :ico) || Map.get(entry, "ico")}
                </dd>
              </div>
            <% end %>
          </dl>
        </div>
      <% end %>
    </div>
    """
  end

  attr :results, :any, required: true

  @spec cuzk_results(term()) :: term()
  def cuzk_results(assigns) do
    assigns = assign(assigns, :normalized, normalize_results(assigns.results))

    ~H"""
    <div class="space-y-4">
      <h2 class="text-xl font-semibold text-white mb-4">
        ČÚZK Property Results ({length(@normalized)} found)
      </h2>
      <%= for property <- @normalized do %>
        <div class="bg-white/5 rounded-lg shadow-sm border border-white/5 p-6">
          <dl class="grid grid-cols-1 gap-x-4 gap-y-4 lg:grid-cols-2">
            <%= if Map.get(property, :address) || Map.get(property, "address") do %>
              <div>
                <dt class="text-sm font-medium text-gray-400">Address</dt>
                <dd class="mt-1 text-sm text-white">
                  {Map.get(property, :address) || Map.get(property, "address")}
                </dd>
              </div>
            <% end %>
            <%= if Map.get(property, :owner) || Map.get(property, "owner") do %>
              <div>
                <dt class="text-sm font-medium text-gray-400">Owner</dt>
                <dd class="mt-1 text-sm text-white">
                  {Map.get(property, :owner) || Map.get(property, "owner")}
                </dd>
              </div>
            <% end %>
          </dl>
        </div>
      <% end %>
    </div>
    """
  end

  attr :results, :any, required: true

  # Registries that were not read are listed with their reason (GitLab #2094):
  # a crashed or slow registry is an error inside {:ok, results}, and showing
  # only "Registries Searched" and "Total Matches" made it read as a registry
  # that answered with nothing.
  @spec unified_results(term()) :: term()
  def unified_results(assigns) do
    summary = Map.get(assigns.results, :summary) || Map.get(assigns.results, "summary")

    assigns =
      assigns
      |> assign(:summary, summary)
      |> assign(:answered, summary && length(summary_field(summary, :registries_answered, [])))
      |> assign(:not_read, summary && unread_registries(assigns.results, summary))

    ~H"""
    <div class="space-y-6">
      <h2 class="text-xl font-semibold text-white">Unified Search Results</h2>
      <%= if @summary do %>
        <div class="bg-white/5 rounded-lg shadow-sm border border-white/5 p-6">
          <h3 class="text-lg font-medium text-white mb-4">Summary</h3>
          <dl class="grid grid-cols-1 gap-4 lg:grid-cols-3">
            <div>
              <dt class="text-sm font-medium text-gray-400">
                Registries Searched
              </dt>
              <dd class="mt-1 text-2xl font-semibold text-white">
                {summary_field(@summary, :registries_searched, 0)}
              </dd>
            </div>
            <div>
              <dt class="text-sm font-medium text-gray-400">Registries Answered</dt>
              <dd class="mt-1 text-2xl font-semibold text-white" data-role="registries-answered">
                {@answered}
              </dd>
            </div>
            <div>
              <dt class="text-sm font-medium text-gray-400">
                Matches in the registries that answered
              </dt>
              <dd class="mt-1 text-2xl font-semibold text-white">
                {summary_field(@summary, :total_matches, 0)}
              </dd>
            </div>
          </dl>
          <%= if @not_read != [] do %>
            <div
              class="mt-4 rounded-md border border-amber-500/40 bg-amber-500/10 p-4"
              data-role="registries-not-read"
            >
              <p class="text-sm font-medium text-amber-200">
                Not read: these registries say nothing about the subject.
              </p>
              <ul class="mt-2 list-disc pl-5 text-sm text-amber-100">
                <%= for {name, reason} <- @not_read do %>
                  <li>{name}: {reason}</li>
                <% end %>
              </ul>
            </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp summary_field(summary, key, default) do
    case Map.fetch(summary, key) do
      {:ok, value} -> value
      :error -> Map.get(summary, Atom.to_string(key), default)
    end
  end

  defp unread_registries(results, summary) do
    for registry <- summary_field(summary, :registries_failed, []) do
      reason =
        case Map.get(results, registry) do
          %{reason: reason} -> inspect(reason)
          _ -> "no answer"
        end

      {unified_registry_name(registry), reason}
    end
  end

  defp unified_registry_name(:ares), do: "ARES (Business Registry)"
  defp unified_registry_name(:justice), do: "Justice.cz (Public Register)"
  defp unified_registry_name(:isir), do: "ISIR (Insolvency Registry)"
  defp unified_registry_name(:cuzk), do: "ČÚZK (Property Registry)"
  defp unified_registry_name(registry), do: to_string(registry)
end
