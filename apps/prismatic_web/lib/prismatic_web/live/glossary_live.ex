defmodule PrismaticWeb.GlossaryLive do
  @moduledoc """
  Glossary LiveView - Browse and search platform terminology.

  Provides an interactive glossary interface with search, domain filtering,
  and complexity-level badges. Data sourced from GlossaryContext.

  Route: /glossary
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Contexts.GlossaryContext

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    terms = safe_list_terms([])

    socket =
      socket
      |> assign(:page_title, "Glossary")
      |> assign(:current_page, :glossary)
      |> assign(:terms, terms)
      |> assign(:search, "")
      |> assign(:domain_filter, nil)
      |> assign(:domains, extract_domains(terms))

    {:ok, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-white">Glossary</h1>
        <p class="mt-2 text-gray-400">
          Platform terminology, concepts, and definitions
        </p>
      </div>

      <!-- Search and Filter Bar -->
      <div class="mb-6 flex flex-col sm:flex-row gap-4">
        <div class="flex-1">
          <div class="relative">
            <div class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none">
              <svg
                class="w-4 h-4 text-gray-500"
                aria-hidden="true"
                fill="none"
                viewBox="0 0 20 20"
              >
                <path
                  stroke="currentColor"
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="m19 19-4-4m0-7A7 7 0 1 1 1 8a7 7 0 0 1 14 0Z"
                />
              </svg>
            </div>
            <input
              type="text"
              name="search"
              value={@search}
              phx-keyup="search"
              phx-debounce="300"
              placeholder="Search terms..."
              class="block w-full p-2.5 pl-10 text-sm text-white bg-gray-800 border border-gray-700 rounded-lg focus:ring-indigo-500 focus:border-indigo-500"
            />
          </div>
        </div>
        <div>
          <select
            name="domain"
            phx-change="filter_domain"
            class="block w-full p-2.5 text-sm text-white bg-gray-800 border border-gray-700 rounded-lg focus:ring-indigo-500 focus:border-indigo-500"
          >
            <option value="">All Domains</option>
            <%= for domain <- @domains do %>
              <option value={domain} selected={@domain_filter == domain}>{humanize_domain(domain)}</option>
            <% end %>
          </select>
        </div>
      </div>

      <!-- Stats -->
      <div class="mb-6 flex gap-4">
        <div class="px-4 py-2 bg-gray-800/50 rounded-lg border border-gray-700/50">
          <span class="text-sm text-gray-400">Total Terms</span>
          <span class="ml-2 text-lg font-semibold text-white">{length(@terms)}</span>
        </div>
        <div class="px-4 py-2 bg-gray-800/50 rounded-lg border border-gray-700/50">
          <span class="text-sm text-gray-400">Domains</span>
          <span class="ml-2 text-lg font-semibold text-white">{length(@domains)}</span>
        </div>
      </div>

      <!-- Terms Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        <%= for term <- @terms do %>
          <div class="p-4 bg-gray-800/50 rounded-lg border border-gray-700/50 hover:border-indigo-500/30 transition-colors">
            <h3 class="text-lg font-semibold text-white mb-2">
              {Map.get(term, :title, Map.get(term, "title", "Untitled"))}
            </h3>
            <%= if definition = Map.get(term, :definition, Map.get(term, "definition")) do %>
              <p class="text-sm text-gray-400 line-clamp-3">{definition}</p>
            <% end %>
            <div class="mt-3 flex flex-wrap gap-2">
              <%= if domain = Map.get(term, :domain, Map.get(term, "domain")) do %>
                <span class="px-2 py-0.5 text-xs font-medium bg-indigo-500/20 text-indigo-300 rounded-full">
                  {humanize_domain(domain)}
                </span>
              <% end %>
              <%= if level = Map.get(term, :complexity_level, Map.get(term, "complexity_level")) do %>
                <span class={[
                  "px-2 py-0.5 text-xs font-medium rounded-full",
                  complexity_badge_class(level)
                ]}>
                  {level}
                </span>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>

      <!-- Empty State -->
      <%= if @terms == [] do %>
        <div class="text-center py-12">
          <svg
            class="mx-auto h-12 w-12 text-gray-600"
            fill="none"
            viewBox="0 0 24 24"
            stroke="currentColor"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"
            />
          </svg>
          <h3 class="mt-4 text-lg font-medium text-gray-300">No terms found</h3>
          <p class="mt-2 text-sm text-gray-500">
            <%= if @search != "" do %>
              No results for "{@search}". Try a different search term.
            <% else %>
              Glossary terms will appear here once loaded.
            <% end %>
          </p>
        </div>
      <% end %>
    </div>
    """
  end

  @impl true
  @spec handle_event(String.t(), map(), term()) :: term()
  def handle_event("search", %{"value" => search_text}, socket) do
    terms =
      if search_text != "" do
        safe_search_terms(search_text)
      else
        safe_list_terms(domain_filter_opts(socket.assigns.domain_filter))
      end

    {:noreply, assign(socket, search: search_text, terms: terms)}
  end

  def handle_event("filter_domain", %{"domain" => domain}, socket) do
    domain_filter = if domain == "", do: nil, else: domain

    terms =
      if socket.assigns.search != "" do
        safe_search_terms(socket.assigns.search)
      else
        safe_list_terms(domain_filter_opts(domain_filter))
      end

    {:noreply, assign(socket, domain_filter: domain_filter, terms: terms)}
  end

  # Private helpers

  @spec safe_list_terms(keyword()) :: list()
  defp safe_list_terms(opts) do
    GlossaryContext.list_glossary_terms(opts)
  rescue
    _ -> []
  end

  @spec safe_search_terms(String.t()) :: list()
  defp safe_search_terms(query) do
    GlossaryContext.search_glossary_terms(query)
  rescue
    _ -> []
  end

  @spec domain_filter_opts(String.t() | nil) :: keyword()
  defp domain_filter_opts(nil), do: []
  defp domain_filter_opts(domain), do: [domain: domain]

  @spec extract_domains(list()) :: list(String.t())
  defp extract_domains(terms) do
    terms
    |> Enum.map(&(Map.get(&1, :domain, Map.get(&1, "domain"))))
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @spec humanize_domain(String.t() | atom()) :: String.t()
  defp humanize_domain(domain) when is_atom(domain), do: humanize_domain(Atom.to_string(domain))

  defp humanize_domain(domain) when is_binary(domain) do
    domain
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  @spec complexity_badge_class(String.t() | atom()) :: String.t()
  defp complexity_badge_class(level) when is_atom(level),
    do: complexity_badge_class(Atom.to_string(level))

  defp complexity_badge_class("beginner"), do: "bg-green-500/20 text-green-300"
  defp complexity_badge_class("intermediate"), do: "bg-yellow-500/20 text-yellow-300"
  defp complexity_badge_class("advanced"), do: "bg-orange-500/20 text-orange-300"
  defp complexity_badge_class("expert"), do: "bg-red-500/20 text-red-300"
  defp complexity_badge_class(_), do: "bg-gray-500/20 text-gray-300"
end
