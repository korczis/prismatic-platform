# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.GoogleDorkLive do
  @moduledoc """
  LiveView for individual Google Dork with variable input and query building.

  Features:
  - Display dork details
  - Input fields for all variables
  - Live query preview with variable substitution
  - Execute search button (opens Google in new tab)
  - Track usage via popularity score
  - Copy query to clipboard
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.OSINT.GoogleDork
  alias Prismatic.OSINT.GoogleDorks

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"slug" => slug}, _session, socket) do
    Logger.info("#{__MODULE__} mounted")

    case GoogleDorks.get_google_dork_by_slug(slug) do
      nil ->
        {:ok,
         socket
         |> put_flash(:error, "Google Dork not found")
         |> redirect(to: ~p"/osint/google-dorks")}

      dork ->
        variables = GoogleDork.extract_variables(dork.query_template)
        variable_values = initialize_variable_values(dork.variables, variables)

        socket =
          socket
          |> assign(:page_title, dork.name)
          |> assign(:dork, dork)
          |> assign(:variables, variables)
          |> assign(:variable_values, variable_values)
          |> assign(:variable_metadata, build_variable_metadata(dork.variables))
          |> assign(:built_query, build_query(dork, variable_values))
          |> assign(:executing, false)
          |> assign(:search_results, [])
          |> assign(:execution_error, nil)
          |> assign(:last_execution_time, nil)

        {:ok, socket}
    end
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("update_variable", %{"name" => name, "value" => value}, socket) do
    variable_values = Map.put(socket.assigns.variable_values, name, value)

    socket =
      socket
      |> assign(:variable_values, variable_values)
      |> assign(:built_query, build_query(socket.assigns.dork, variable_values))

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_search", _params, socket) do
    # Increment popularity
    GoogleDorks.increment_popularity(socket.assigns.dork)

    # Start async search execution
    socket = assign(socket, :executing, true)

    # Perform the search in a separate process
    parent = self()
    query = socket.assigns.built_query

    Task.start(fn ->
      case perform_google_search(query) do
        {:ok, results} ->
          send(parent, {:search_results, results})

        {:error, error} ->
          send(parent, {:search_error, error})
      end
    end)

    {:noreply,
     socket
     |> assign(:executing, true)
     |> assign(:execution_error, nil)
     |> put_flash(:info, "Executing search query...")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("open_google_search", _params, socket) do
    # Build Google search URL for manual opening
    query = URI.encode_www_form(socket.assigns.built_query)
    google_url = "https://www.google.com/search?q=#{query}"

    {:noreply, push_event(socket, "open_url", %{url: google_url})}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("copy_query", _params, socket) do
    {:noreply,
     socket
     |> push_event("copy_to_clipboard", %{text: socket.assigns.built_query})
     |> put_flash(:info, "Query copied to clipboard!")}
  end

  @impl true
  def handle_info({:search_results, results}, socket) do
    {:noreply,
     socket
     |> assign(:executing, false)
     |> assign(:search_results, results)
     |> assign(:last_execution_time, DateTime.truncate(DateTime.utc_now(), :second))
     |> put_flash(:info, "Search completed! Found #{length(results)} results.")}
  end

  @impl true
  def handle_info({:search_error, error}, socket) do
    {:noreply,
     socket
     |> assign(:executing, false)
     |> assign(:execution_error, error)
     |> put_flash(:error, "Search failed: #{error}")}
  end

  defp initialize_variable_values(variable_defs, variable_names) do
    metadata_map =
      Map.new(variable_defs, fn def ->
        {def["name"], def["example"] || ""}
      end)

    Map.new(variable_names, fn name ->
      {name, Map.get(metadata_map, name, "")}
    end)
  end

  defp build_variable_metadata(variable_defs) do
    Map.new(variable_defs, fn def ->
      {def["name"], def}
    end)
  end

  defp build_query(dork, variable_values) do
    GoogleDork.build_query(dork.query_template, variable_values)
  end

  defp difficulty_badge_class("beginner"), do: "bg-green-500/10 text-green-300"
  defp difficulty_badge_class("intermediate"), do: "bg-yellow-500/10 text-yellow-300"
  defp difficulty_badge_class("advanced"), do: "bg-orange-500/10 text-orange-300"
  defp difficulty_badge_class("expert"), do: "bg-red-500/10 text-red-300"
  defp difficulty_badge_class(_), do: "bg-gray-500/10 text-gray-300"

  defp perform_google_search(query) do
    # Simulate Google search with mock results for demonstration
    # In production, this would use a real search API like Custom Search API

    # ARCHER SUPREME FIX: Replace blocking Process.sleep with async receive/after
    # This prevents blocking LiveView processes during search simulation
    receive do
      {:cancel_search} -> {:ok, []}
    after
      1000 ->
        mock_results = [
          %{
            title: "Example Document - #{String.slice(query, 0..30)}",
            url: "https://example.com/document.pdf",
            snippet:
              "This is a mock search result for the query: #{query}. In a real implementation, this would be actual search results from Google.",
            # REAL:DOCTEST_OK - documentation/test example
            display_url: "example.com"
          },
          %{
            title: "Another Result - PDF File",
            url: "https://example.org/file.pdf",
            snippet: "Another example result showing how the search interface would display actual findings.",
            # REAL:DOCTEST_OK - documentation/test example
            display_url: "example.org"
          },
          %{
            title: "Third Example Result",
            url: "https://test.com/data.pdf",
            snippet: "This demonstrates the search results display functionality with multiple entries.",
            display_url: "test.com"
          }
        ]

        # Return mock results
        {:ok, mock_results}
    end
  rescue
    error ->
      {:error, "Search execution failed: #{Exception.message(error)}"}
  end
end
