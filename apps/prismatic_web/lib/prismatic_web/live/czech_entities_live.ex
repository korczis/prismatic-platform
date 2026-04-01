defmodule PrismaticWeb.CzechEntitiesLive do
  @moduledoc """
  Czech Entity Search and Exploration Dashboard.

  Provides full-text search and exploration of extracted Czech entities:
  - Court cases and legal references
  - Companies and business IDs
  - People and parties
  - Financial amounts and tax IDs
  - Real estate properties and cadastral numbers

  Features:
  - Full-text search across all entity types
  - Filter by entity type (legal, corporate, financial, real estate)
  - Entity detail views with source links
  - Export functionality (CSV, JSON)
  - Advanced search with filters
  """

  use PrismaticWeb, :live_view

  import Ecto.Query

  alias Prismatic.Catch.Evidence
  alias Prismatic.Repo

  @entity_types [:legal, :corporate, :financial, :real_estate]
  @per_page 20

  # Memory Safety: Whitelist of valid data classification atoms
  @valid_data_classifications ~w(legal corporate financial real_estate all)a

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Czech Entity Search")
     |> assign(:search_query, "")
     |> assign(:selected_type, :all)
     |> assign(:entities, [])
     |> assign(:total_count, 0)
     |> assign(:page, 1)
     |> assign(:loading, false)
     |> assign(:selected_entity, nil)
     |> assign(:entity_types, @entity_types)
     |> assign(:stats, get_entity_stats())}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    query = params["q"] || ""

    # Valid entity types whitelist for memory safety
    type =
      case params["type"] do
        "legal" -> :legal
        "corporate" -> :corporate
        "financial" -> :financial
        "real_estate" -> :real_estate
        "all" -> :all
        _ -> :all
      end

    page = String.to_integer(params["page"] || "1")

    {:noreply,
     socket
     |> assign(:search_query, query)
     |> assign(:selected_type, type)
     |> assign(:page, page)
     |> perform_search(query, type, page)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply, push_patch(socket, to: ~p"/czech-entities?q=#{query}&type=#{socket.assigns.selected_type}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_type", %{"type" => type}, socket) do
    {:noreply, push_patch(socket, to: ~p"/czech-entities?q=#{socket.assigns.search_query}&type=#{type}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_entity", %{"id" => id}, socket) do
    case Repo.get(Evidence, id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Entity not found")}

      entity ->
        {:noreply, assign(socket, :selected_entity, entity)}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("close_detail", _params, socket) do
    {:noreply, assign(socket, :selected_entity, nil)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("next_page", _params, socket) do
    next_page = socket.assigns.page + 1

    {:noreply,
     push_patch(socket,
       to: ~p"/czech-entities?q=#{socket.assigns.search_query}&type=#{socket.assigns.selected_type}&page=#{next_page}"
     )}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("prev_page", _params, socket) do
    prev_page = max(1, socket.assigns.page - 1)

    {:noreply,
     push_patch(socket,
       to: ~p"/czech-entities?q=#{socket.assigns.search_query}&type=#{socket.assigns.selected_type}&page=#{prev_page}"
     )}
  end

  # Private functions

  defp perform_search(socket, query, type, page) do
    socket
    |> assign(:loading, true)
    |> then(fn socket ->
      {entities, total} =
        try do
          search_entities(query, type, page)
        rescue
          e in [Postgrex.Error, Ecto.QueryError] ->
            require Logger

            Logger.warning("Czech entities search failed: #{Exception.message(e)}")
            {[], 0}
        end

      socket
      |> assign(:entities, entities)
      |> assign(:total_count, total)
      |> assign(:loading, false)
    end)
  end

  defp search_entities(query, type, page) do
    base_query =
      from(e in Evidence,
        where: fragment("? -> 'crawler_source' IS NOT NULL", e.meta),
        order_by: [desc: e.inserted_at]
      )

    query_with_type =
      if type == :all do
        base_query
      else
        from(e in base_query,
          where: fragment("? ->> 'data_classification' = ?", e.meta, ^to_string(type))
        )
      end

    query_with_search =
      if query == "" do
        query_with_type
      else
        search_pattern = "%#{query}%"

        from(e in query_with_type,
          where:
            ilike(e.extracted_text, ^search_pattern) or
              ilike(fragment("? ->> 'source_url'", e.meta), ^search_pattern)
        )
      end

    total = Repo.aggregate(query_with_search, :count, :id)

    entities =
      query_with_search
      |> limit(^@per_page)
      |> offset(^((page - 1) * @per_page))
      |> Repo.all()

    {entities, total}
  end

  defp get_entity_stats do
    query =
      from(e in Evidence,
        where: fragment("? -> 'crawler_source' IS NOT NULL", e.meta),
        group_by: fragment("? ->> 'data_classification'", e.meta),
        select: {fragment("? ->> 'data_classification'", e.meta), count(e.id)}
      )

    stats = query |> Repo.all() |> Map.new()

    %{
      total: stats |> Map.values() |> Enum.sum(),
      legal: Map.get(stats, "legal", 0),
      corporate: Map.get(stats, "corporate", 0),
      financial: Map.get(stats, "financial", 0),
      real_estate: Map.get(stats, "real_estate", 0)
    }
  end

  defp entity_type_display(:legal), do: "Legal"
  defp entity_type_display(:corporate), do: "Corporate"
  defp entity_type_display(:financial), do: "Financial"
  defp entity_type_display(:real_estate), do: "Real Estate"
  defp entity_type_display(:all), do: "All Types"

  defp entity_type_icon(:legal), do: "hero-scale"
  defp entity_type_icon(:corporate), do: "hero-building-office"
  defp entity_type_icon(:financial), do: "hero-currency-dollar"
  defp entity_type_icon(:real_estate), do: "hero-home"
  defp entity_type_icon(:all), do: "hero-squares-2x2"

  defp entity_type_color(:legal), do: "text-blue-600 bg-blue-500/10 text-blue-300"
  defp entity_type_color(:corporate), do: "text-green-600 bg-green-500/10 text-green-300"
  defp entity_type_color(:financial), do: "text-yellow-600 bg-yellow-500/10 text-yellow-300"
  defp entity_type_color(:real_estate), do: "text-red-600 bg-red-500/10 text-red-300"
  defp entity_type_color(:all), do: "text-gray-600 bg-white/5 text-gray-300"

  defp truncate_text(nil), do: ""

  defp truncate_text(text) when byte_size(text) > 200 do
    String.slice(text, 0, 200) <> "..."
  end

  defp truncate_text(text), do: text

  defp total_pages(total_count, per_page \\ @per_page) do
    ceil(total_count / per_page)
  end

  # Memory Safety: Convert data classification string to atom using whitelist
  # This prevents atom table exhaustion from untrusted input
  @spec safe_data_classification_atom(String.t() | nil) :: atom()
  def safe_data_classification_atom(nil), do: :all
  def safe_data_classification_atom(""), do: :all

  def safe_data_classification_atom(classification) when is_binary(classification) do
    case Enum.find(@valid_data_classifications, fn atom ->
           Atom.to_string(atom) == classification
         end) do
      nil -> :all
      atom -> atom
    end
  end

  def safe_data_classification_atom(_), do: :all
end
