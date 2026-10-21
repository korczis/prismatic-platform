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
     |> assign(:results_total, nil)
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
     |> assign(:results_total, nil)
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

    {:noreply, apply_ares_result(socket, search_ares(query))}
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

    # search_cuzk/1 only answers why ČÚZK was not searched.
    case search_cuzk(query) do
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

  @doc """
  Assigns the answer of an ARES tab search (GitLab #2122).

  A page ARES cut off (`{:partial, page, total}`) is shown with the number
  ARES stated, never as the whole list. An error clears the previous results
  and their stated total, so an earlier page is not shown under the new query
  as if it were its answer.
  """
  @spec apply_ares_result(
          Socket.t(),
          {:ok, list(map())} | {:partial, list(map()), pos_integer()} | {:error, term()}
        ) :: Socket.t()
  def apply_ares_result(socket, {:ok, results}) do
    socket
    |> assign(:results, results)
    |> assign(:results_total, nil)
    |> assign(:loading, false)
  end

  def apply_ares_result(socket, {:partial, results, total}) do
    socket
    |> assign(:results, results)
    |> assign(:results_total, total)
    |> assign(:loading, false)
  end

  def apply_ares_result(socket, {:error, reason}) do
    socket
    |> assign(:error, format_error(reason))
    |> assign(:results, nil)
    |> assign(:results_total, nil)
    |> assign(:loading, false)
  end

  # Private helper functions

  @spec search_ares(String.t()) ::
          {:ok, list(map())} | {:partial, list(map()), pos_integer()} | {:error, term()}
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

  @doc """
  The ČÚZK tab's search. It sends no request.

  `nahlizenidokn.cuzk.cz` answers every request, the address search included,
  with a bot-protection challenge (see `Prismatic.Registries.CuzkClient`), and
  `CuzkClient.search_by_owner/1` already answers `:not_publicly_searchable`
  without asking (GitLab #2094). `CuzkClient.search_by_address/2` still asks
  and reads any 200 page with selectors that were never verified against a
  real result page, so a page it cannot read came back as `{:ok, []}`, "0
  found" (GitLab #2124). The tab therefore reports ČÚZK as not searched, and
  asks for an address first so the message is about the registry, not the
  input.

      iex> PrismaticWeb.CzechRegistriesLive.search_cuzk("Katlářská 123, Brno")
      {:error, :not_publicly_searchable}

      iex> PrismaticWeb.CzechRegistriesLive.search_cuzk("Jan Novák")
      {:error, :address_required}
  """
  @spec search_cuzk(String.t()) :: {:error, :not_publicly_searchable | :address_required}
  def search_cuzk(query) do
    with {:ok, _address} <- cuzk_address(query) do
      {:error, :not_publicly_searchable}
    end
  end

  @doc """
  Reads a ČÚZK tab query as an address, `"street, city"`.

  Returns `{:error, :address_required}` for anything else, and no request is
  sent for it (GitLab #2124). The tab used to split the query on spaces and
  commas, take the first word as the street and the first longer word as the
  city, or `"Brno"` when there was none: an owner name such as `"Jan Novák"`
  became street `"Jan"` in city `"Novák"`, and a query of separators only
  answered `{:ok, []}`, "no property" for a search never sent.

      iex> PrismaticWeb.CzechRegistriesLive.cuzk_address("Katlářská 123, Brno")
      {:ok, {"Katlářská 123", "Brno"}}

      iex> PrismaticWeb.CzechRegistriesLive.cuzk_address("Jan Novák")
      {:error, :address_required}

      iex> PrismaticWeb.CzechRegistriesLive.cuzk_address(" , ")
      {:error, :address_required}
  """
  @spec cuzk_address(String.t()) :: {:ok, {String.t(), String.t()}} | {:error, :address_required}
  def cuzk_address(query) when is_binary(query) do
    query
    |> String.split(",", parts: 2)
    |> Enum.map(&String.trim/1)
    |> case do
      [street, city] when street != "" and city != "" -> {:ok, {street, city}}
      _other -> {:error, :address_required}
    end
  end

  @spec search_unified(String.t()) :: {:ok, map()} | {:error, term()}
  defp search_unified(query) do
    CzechRegistryClient.comprehensive_search(query)
  end

  @doc """
  The message shown for a search that did not answer.

  A registry that was not read says so; it never reads as "no results". ČÚZK's
  `:not_publicly_searchable` used to fall through to "An unexpected error
  occurred" (GitLab #2124).

  `Prismatic.Registries.AresClient` answers a non-200 status as
  `{:api_error, status, body}`, a 200 answer it cannot read as
  `{:unexpected_response, body}` and any other failure as
  `{:unexpected_error, reason}`. All three used to fall through to "An
  unexpected error occurred", so an ARES 503 did not name its status
  (GitLab #2143). The body is never shown.

      iex> PrismaticWeb.CzechRegistriesLive.format_error({:api_error, 503, "<html>"})
      "Registry API error (HTTP 503)"

      iex> PrismaticWeb.CzechRegistriesLive.format_error({:unexpected_response, "<html>"})
      "The registry answered with a response that could not be read, so it was not checked"

      iex> PrismaticWeb.CzechRegistriesLive.format_error({:unexpected_error, :closed})
      "The registry request failed unexpectedly, so the registry was not checked"
  """
  @spec format_error(term()) :: String.t()
  def format_error(:not_found), do: "No results found"

  def format_error(:not_publicly_searchable),
    do:
      "ČÚZK was not searched: nahlizenidokn.cuzk.cz answers every request with a " <>
        "bot-protection challenge, so the property registry has no public search. " <>
        "This says nothing about who owns what."

  def format_error(:address_required),
    do:
      "Enter an address as \"street, city\" (e.g. Katlářská 123, Brno). ČÚZK has no " <>
        "public search by owner name, so no search was sent."

  def format_error(:not_implemented), do: "This lookup is not implemented, so the registry was not checked."

  def format_error({:api_error, status, _body}), do: "Registry API error (HTTP #{status})"

  # `JusticeClient`'s insolvency requests still answer a non-200 status in
  # this two-element shape.
  def format_error({:api_error, status}), do: "Registry API error (HTTP #{status})"

  def format_error({:unexpected_response, _body}),
    do: "The registry answered with a response that could not be read, so it was not checked"

  def format_error({:unexpected_error, _reason}),
    do: "The registry request failed unexpectedly, so the registry was not checked"

  def format_error({:request_failed, _reason}), do: "Registry request failed - please try again"
  def format_error({:parse_error, _reason}), do: "Failed to parse registry response"
  def format_error(_), do: "An unexpected error occurred"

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

  attr :stated_total, :integer,
    default: nil,
    doc: "ARES's `pocetCelkem` when it matched more subjects than it returned"

  @spec ares_results(term()) :: term()
  def ares_results(assigns) do
    assigns = assign(assigns, :normalized, normalize_results(assigns.results))

    ~H"""
    <div class="space-y-4">
      <h2 class="text-xl font-semibold text-white mb-4">
        <%= if @stated_total do %>
          ARES Results ({length(@normalized)} shown of {@stated_total} found)
        <% else %>
          ARES Results ({length(@normalized)} found)
        <% end %>
      </h2>
      <p :if={@stated_total} data-role="ares-list-incomplete" class="text-sm text-amber-300">
        ARES returned only the first {length(@normalized)} of {@stated_total} matching subjects;
        the list is incomplete. Narrow the search to see the rest.
      </p>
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
      |> assign(:incomplete, incomplete_registries(assigns.results))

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
          <%= if @incomplete != [] do %>
            <div
              class="mt-4 rounded-md border border-amber-500/40 bg-amber-500/10 p-4"
              data-role="registries-incomplete"
            >
              <p class="text-sm font-medium text-amber-200">
                Incomplete: these registries returned only the first page of their matches,
                and the count above includes only that page.
              </p>
              <ul class="mt-2 list-disc pl-5 text-sm text-amber-100">
                <%= for {name, returned, stated} <- @incomplete do %>
                  <li>{name}: {returned} returned of {stated || "an unstated number"} matched</li>
                <% end %>
              </ul>
            </div>
          <% end %>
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

  # Registries whose answer is the first page of a longer list (GitLab #2122):
  # `CzechRegistryClient.comprehensive_search/2` marks them `truncated: true`
  # with the count the registry stated. `total_matches` counts only the page.
  defp incomplete_registries(results) do
    for registry <- [:ares, :justice, :isir, :cuzk],
        %{truncated: true} = entry <- [Map.get(results, registry)] do
      returned = entry |> Map.get(:data) |> List.wrap() |> length()
      {unified_registry_name(registry), returned, Map.get(entry, :stated_count)}
    end
  end

  defp unified_registry_name(:ares), do: "ARES (Business Registry)"
  defp unified_registry_name(:justice), do: "Justice.cz (Public Register)"
  defp unified_registry_name(:isir), do: "ISIR (Insolvency Registry)"
  defp unified_registry_name(:cuzk), do: "ČÚZK (Property Registry)"
  defp unified_registry_name(registry), do: to_string(registry)
end
