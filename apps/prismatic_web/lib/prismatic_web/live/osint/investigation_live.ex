defmodule PrismaticWeb.Osint.InvestigationLive do
  @moduledoc """
  OSINT Investigation Hub — two-mode investigation interface.

  **Free-text mode**: Enter arbitrary text, backend extracts entities
  (emails, IPs, domains, ICOs, names), auto-selects relevant OSINT tools,
  executes them, and persists a full investigation report to DB.

  **Provider selection mode**: Browse Flowbite-grouped OSINT tool catalog,
  manually select tools, enter a query, execute, and persist results.

  Both modes produce persistent investigation cases with stable UUIDs,
  re-runnable individual tools, and JSON export.

  The tool catalogue is read through `PrismaticOsintCore.ToolRegistry.Guard`. When
  the registry is dormant or exits mid-call, the page shows "OSINT tool catalogue
  unavailable" instead of answering 500 or showing an empty catalogue (GitLab #2114).
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Flowbite

  alias Phoenix.LiveView.Socket
  alias PrismaticOsintCore.EntityExtractor
  alias PrismaticOsintCore.InvestigationOrchestrator
  alias PrismaticOsintCore.ToolRegistry.Guard, as: ToolRegistryGuard
  alias PrismaticWeb.Components.ToolCatalogueUnavailable

  require Logger

  @compile {:no_warn_undefined,
            [
              EntityExtractor,
              InvestigationOrchestrator
            ]}

  @impl true
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    tool_catalogue = load_tool_catalog()
    history = load_history()

    socket =
      socket
      |> assign(:page_title, "OSINT Investigation Hub")
      |> assign(:active_tab, :freetext)
      |> assign(:status, :idle)
      |> assign(:progress, 0)
      |> assign(:current_tool, nil)
      |> assign(:freetext, "")
      |> assign(:extracted_entities, nil)
      |> assign(:suggested_tools, [])
      |> assign(:selected_tools, MapSet.new())
      |> assign(:provider_query, "")
      |> assign_tool_catalogue(tool_catalogue)
      |> assign(:investigation_id, nil)
      |> assign(:tool_statuses, %{})
      |> assign(:results, [])
      |> assign(:report, nil)
      |> assign(:history, history)
      |> assign(:expanded_results, MapSet.new())
      |> assign(:show_investigation, nil)

    # Provide user feedback if history failed to load
    socket =
      if Enum.empty?(history) do
        put_flash(socket, :info, "No recent investigations found or history temporarily unavailable.")
      else
        socket
      end

    {:ok, socket}
  end

  @impl true
  @spec handle_params(map(), String.t(), Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_params(%{"id" => id}, _uri, socket) do
    case InvestigationOrchestrator.get_investigation(id) do
      {:ok, investigation} ->
        socket =
          socket
          |> assign(:show_investigation, investigation)
          |> assign(:investigation_id, id)
          |> assign(:status, :viewing)
          |> assign(:results, build_results_from_investigation(investigation))
          |> assign(:report, get_latest_report(investigation))

        {:noreply, socket}

      {:error, _} ->
        {:noreply,
         socket
         |> put_flash(:error, "Investigation not found")
         |> push_navigate(to: ~p"/osint/investigations")}
    end
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  # ── Events ──────────────────────────────────────────────────────────────

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    tab_atom = String.to_existing_atom(tab)
    {:noreply, assign(socket, :active_tab, tab_atom)}
  end

  # Free-text mode events

  def handle_event("update_freetext", %{"text" => text}, socket) do
    {:noreply, assign(socket, :freetext, text)}
  end

  def handle_event("analyze_text", _params, socket) do
    text = socket.assigns.freetext

    if String.trim(text) == "" do
      {:noreply, put_flash(socket, :error, "Please enter some text to analyze")}
    else
      entities = EntityExtractor.extract(text)
      suggested = EntityExtractor.suggest_tools(entities)

      socket = assign(socket, :extracted_entities, entities)

      # Suggest only tools that exist in the registry. A registry that cannot be read
      # is reported as such; it does not silently drop every suggestion.
      case registered_tool_slugs() do
        {:ok, existing_slugs} ->
          valid_suggestions = Enum.filter(suggested, &(&1 in existing_slugs))

          # The registry answers now: re-read the catalogue so the providers tab and
          # the unavailable notice match it, whatever it was at mount.
          socket =
            socket
            |> assign(:suggested_tools, valid_suggestions)
            |> assign(:selected_tools, MapSet.new(valid_suggestions))
            |> assign_tool_catalogue(load_tool_catalog())

          {:noreply, socket}

        {:error, reason} ->
          socket =
            socket
            |> assign(:suggested_tools, [])
            |> assign(:selected_tools, MapSet.new())
            |> assign_tool_catalogue({:error, reason})
            |> put_flash(
              :error,
              "OSINT tool catalogue unavailable: " <> ToolRegistryGuard.describe(reason)
            )

          {:noreply, socket}
      end
    end
  end

  def handle_event("start_freetext_investigation", _params, socket) do
    selected = MapSet.to_list(socket.assigns.selected_tools)

    if Enum.empty?(selected) do
      {:noreply, put_flash(socket, :error, "No tools selected")}
    else
      query = socket.assigns.freetext
      entities = socket.assigns.extracted_entities

      identifier_type = infer_identifier_type(entities)

      params = %{
        query: query,
        identifier_type: identifier_type,
        tool_slugs: selected,
        title: "Free-text investigation",
        metadata: %{
          mode: "freetext",
          entities: summarize_entities(entities)
        }
      }

      case InvestigationOrchestrator.start_investigation(params) do
        {:ok, case_id} ->
          if connected?(socket) do
            Phoenix.PubSub.subscribe(
              Prismatic.PubSub,
              "osint:investigation:#{case_id}"
            )
          end

          tool_statuses =
            Map.new(selected, fn slug -> {slug, :pending} end)

          socket =
            socket
            |> assign(:investigation_id, case_id)
            |> assign(:status, :running)
            |> assign(:progress, 0)
            |> assign(:tool_statuses, tool_statuses)
            |> assign(:results, [])
            |> assign(:report, nil)

          {:noreply, socket}

        {:error, reason} ->
          {:noreply, put_flash(socket, :error, "Failed to start: #{inspect(reason)}")}
      end
    end
  end

  # Provider selection mode events

  def handle_event("update_provider_query", %{"query" => query}, socket) do
    {:noreply, assign(socket, :provider_query, query)}
  end

  def handle_event("toggle_tool", %{"slug" => slug}, socket) do
    selected = socket.assigns.selected_tools

    updated =
      if MapSet.member?(selected, slug) do
        MapSet.delete(selected, slug)
      else
        MapSet.put(selected, slug)
      end

    {:noreply, assign(socket, :selected_tools, updated)}
  end

  def handle_event("select_all_category", %{"category" => category}, socket) do
    cat_atom = String.to_existing_atom(category)
    cat_tools = Map.get(socket.assigns.tools_by_category, cat_atom, [])
    slugs = Enum.map(cat_tools, fn {_mod, config} -> config.slug end)
    updated = Enum.reduce(slugs, socket.assigns.selected_tools, &MapSet.put(&2, &1))
    {:noreply, assign(socket, :selected_tools, updated)}
  end

  def handle_event("deselect_all_category", %{"category" => category}, socket) do
    cat_atom = String.to_existing_atom(category)
    cat_tools = Map.get(socket.assigns.tools_by_category, cat_atom, [])
    slugs = Enum.map(cat_tools, fn {_mod, config} -> config.slug end)
    updated = Enum.reduce(slugs, socket.assigns.selected_tools, &MapSet.delete(&2, &1))
    {:noreply, assign(socket, :selected_tools, updated)}
  end

  def handle_event("start_provider_investigation", %{"query" => query}, socket) do
    selected = MapSet.to_list(socket.assigns.selected_tools)

    cond do
      Enum.empty?(selected) ->
        {:noreply, put_flash(socket, :error, "Select at least one tool")}

      String.trim(query) == "" ->
        {:noreply, put_flash(socket, :error, "Enter a search query")}

      true ->
        params = %{
          query: String.trim(query),
          identifier_type: :person,
          tool_slugs: selected,
          title: "Provider-selected investigation",
          metadata: %{mode: "provider_selection", tool_count: length(selected)}
        }

        case InvestigationOrchestrator.start_investigation(params) do
          {:ok, case_id} ->
            if connected?(socket) do
              Phoenix.PubSub.subscribe(
                Prismatic.PubSub,
                "osint:investigation:#{case_id}"
              )
            end

            tool_statuses =
              Map.new(selected, fn slug -> {slug, :pending} end)

            socket =
              socket
              |> assign(:investigation_id, case_id)
              |> assign(:status, :running)
              |> assign(:progress, 0)
              |> assign(:tool_statuses, tool_statuses)
              |> assign(:results, [])
              |> assign(:report, nil)

            {:noreply, socket}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed to start: #{inspect(reason)}")}
        end
    end
  end

  # Shared events

  def handle_event("toggle_result", %{"slug" => slug}, socket) do
    expanded = socket.assigns.expanded_results

    updated =
      if MapSet.member?(expanded, slug) do
        MapSet.delete(expanded, slug)
      else
        MapSet.put(expanded, slug)
      end

    {:noreply, assign(socket, :expanded_results, updated)}
  end

  def handle_event("rerun_tool", %{"slug" => slug}, socket) do
    case_id = socket.assigns.investigation_id

    if case_id do
      case InvestigationOrchestrator.rerun_tool(case_id, slug) do
        {:ok, _} ->
          tool_statuses = Map.put(socket.assigns.tool_statuses, slug, :running)

          {:noreply,
           socket
           |> assign(:tool_statuses, tool_statuses)
           |> put_flash(:info, "Re-running #{slug}...")}

        {:error, reason} ->
          {:noreply, put_flash(socket, :error, "Re-run failed: #{inspect(reason)}")}
      end
    else
      {:noreply, put_flash(socket, :error, "No active investigation")}
    end
  end

  def handle_event("export_json", _params, socket) do
    data = build_export_data(socket)

    case Jason.encode(data, pretty: true) do
      {:ok, json} ->
        {:noreply,
         push_event(socket, "download_file", %{
           filename: "osint_investigation_#{Date.utc_today()}.json",
           content: json,
           mime_type: "application/json"
         })}

      {:error, reason} ->
        Logger.error("JSON export failed: #{inspect(reason)}")

        {:noreply,
         put_flash(
           socket,
           :error,
           "Export failed: Unable to serialize investigation data. Please try again or contact support."
         )}
    end
  end

  def handle_event("new_investigation", _params, socket) do
    history = load_history()

    socket =
      socket
      |> assign(:status, :idle)
      |> assign(:investigation_id, nil)
      |> assign(:extracted_entities, nil)
      |> assign(:suggested_tools, [])
      |> assign(:selected_tools, MapSet.new())
      |> assign(:tool_statuses, %{})
      |> assign(:results, [])
      |> assign(:report, nil)
      |> assign(:show_investigation, nil)
      |> assign(:freetext, "")
      |> assign(:progress, 0)
      |> assign(:history, history)

    # Provide user feedback if history refresh failed
    socket =
      if Enum.empty?(history) do
        put_flash(socket, :info, "Investigation history is temporarily unavailable.")
      else
        socket
      end

    {:noreply, socket}
  end

  def handle_event("view_investigation", %{"id" => id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/osint/investigations/#{id}")}
  end

  # ── PubSub handlers ────────────────────────────────────────────────────

  @impl true
  def handle_info({:investigation_progress, progress}, socket) do
    socket =
      socket
      |> assign(:progress, Map.get(progress, :percentage, socket.assigns.progress))
      |> assign(:current_tool, Map.get(progress, :current_tool))

    {:noreply, socket}
  end

  def handle_info({:tool_started, slug}, socket) do
    tool_statuses = Map.put(socket.assigns.tool_statuses, slug, :running)
    {:noreply, assign(socket, :tool_statuses, tool_statuses)}
  end

  def handle_info({:tool_completed, slug, tool_run}, socket) do
    tool_statuses = Map.put(socket.assigns.tool_statuses, slug, :completed)

    result = %{
      slug: slug,
      status: :completed,
      data: tool_run.result,
      completed_at: tool_run.completed_at || DateTime.truncate(DateTime.utc_now(), :second)
    }

    results = [result | socket.assigns.results]

    {:noreply,
     socket
     |> assign(:tool_statuses, tool_statuses)
     |> assign(:results, results)}
  end

  def handle_info({:tool_failed, slug, error}, socket) do
    tool_statuses = Map.put(socket.assigns.tool_statuses, slug, :failed)

    result = %{
      slug: slug,
      status: :failed,
      data: nil,
      error: error,
      completed_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    results = [result | socket.assigns.results]

    {:noreply,
     socket
     |> assign(:tool_statuses, tool_statuses)
     |> assign(:results, results)}
  end

  def handle_info({:investigation_complete, summary}, socket) do
    history = load_history()

    socket =
      socket
      |> assign(:status, :completed)
      |> assign(:progress, 100)
      |> assign(:current_tool, nil)
      |> assign(:history, history)
      |> put_flash(
        :info,
        "Investigation complete: #{summary.completed}/#{summary.total} tools succeeded"
      )

    {:noreply, socket}
  end

  def handle_info(_message, socket) do
    {:noreply, socket}
  end

  # ── Private helpers ────────────────────────────────────────────────────

  # Reads the categories and each category's tools. A registry that is not running
  # or exits during any of the reads makes the whole catalogue unavailable: a
  # partial catalogue would read as "these are all the tools".
  @spec load_tool_catalog() ::
          {:ok, [atom()], %{atom() => [{module(), map()}]}} | {:error, ToolRegistryGuard.reason()}
  defp load_tool_catalog do
    with {:ok, categories} <- ToolRegistryGuard.get_categories(),
         {:ok, tools_by_category} <- load_tools_by_category(categories) do
      {:ok, categories, tools_by_category}
    else
      {:error, reason} = error ->
        Logger.info("[Osint.InvestigationLive] tool catalogue unavailable: #{inspect(reason)}")
        error
    end
  end

  defp load_tools_by_category(categories) do
    Enum.reduce_while(categories, {:ok, %{}}, fn category, {:ok, acc} ->
      case ToolRegistryGuard.list_tools(%{category: category}) do
        {:ok, tools} -> {:cont, {:ok, Map.put(acc, category, tools)}}
        {:error, _reason} = error -> {:halt, error}
      end
    end)
  end

  defp assign_tool_catalogue(socket, {:ok, categories, tools_by_category}) do
    assign(socket,
      categories: categories,
      tools_by_category: tools_by_category,
      tool_catalogue_error: nil
    )
  end

  defp assign_tool_catalogue(socket, {:error, reason}) do
    assign(socket, categories: [], tools_by_category: %{}, tool_catalogue_error: reason)
  end

  @spec registered_tool_slugs() :: {:ok, [String.t()]} | {:error, ToolRegistryGuard.reason()}
  defp registered_tool_slugs do
    with {:ok, tools} <- ToolRegistryGuard.list_tools() do
      {:ok, Enum.map(tools, fn {_mod, config} -> config.slug end)}
    end
  end

  defp load_history do
    case InvestigationOrchestrator.list_recent(limit: 10) do
      {:ok, cases} ->
        cases

      {:error, reason} ->
        Logger.error("Failed to load investigation history: #{inspect(reason)}")
        []
    end
  rescue
    exception ->
      Logger.error("Unexpected error loading investigation history: #{Exception.message(exception)}")
      []
  end

  defp infer_identifier_type(entities) when is_map(entities) do
    cond do
      entities.emails != [] -> :email
      entities.icos != [] -> :ico
      entities.domains != [] -> :domain
      entities.ips != [] -> :ip
      entities.urls != [] -> :url
      entities.phone_numbers != [] -> :phone
      entities.names != [] -> :person
      true -> :person
    end
  end

  defp infer_identifier_type(_), do: :person

  defp summarize_entities(nil), do: %{}

  defp summarize_entities(entities) do
    entities
    |> Map.from_struct()
    |> Enum.reject(fn {_k, v} -> v == [] end)
    |> Map.new(fn {k, v} -> {to_string(k), v} end)
  rescue
    exception ->
      Logger.warning("Entity struct conversion failed, trying fallback: #{Exception.message(exception)}")

      try do
        entities
        |> Enum.reject(fn {_k, v} -> v == [] end)
        |> Map.new(fn {k, v} -> {to_string(k), v} end)
      rescue
        fallback_exception ->
          Logger.error("Entity summarization completely failed: #{Exception.message(fallback_exception)}")
          %{}
      end
  end

  defp build_results_from_investigation(investigation) do
    case investigation.latest_run do
      nil ->
        []

      %{results: results} ->
        Enum.map(results, fn ir_result ->
          data = ir_result.data || %{}

          %{
            slug: ir_result.agent_id,
            status: if(Map.get(data, "status") == "failed", do: :failed, else: :completed),
            data: Map.get(data, "result"),
            error: Map.get(data, "error"),
            completed_at: ir_result.inserted_at
          }
        end)
    end
  end

  defp get_latest_report(investigation) do
    case investigation.latest_run do
      %{report: report} when not is_nil(report) -> report
      _ -> nil
    end
  end

  defp build_export_data(socket) do
    %{
      investigation_id: socket.assigns.investigation_id,
      status: socket.assigns.status,
      results:
        Enum.map(socket.assigns.results, fn r ->
          %{
            tool: r.slug,
            status: r.status,
            data: r.data,
            error: Map.get(r, :error)
          }
        end),
      exported_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  # ── View helpers ───────────────────────────────────────────────────────

  @spec tool_status_class(atom()) :: String.t()
  def tool_status_class(:pending), do: "text-gray-400"
  def tool_status_class(:running), do: "text-blue-400 animate-pulse"
  def tool_status_class(:completed), do: "text-green-400"
  def tool_status_class(:failed), do: "text-red-400"
  def tool_status_class(_), do: "text-gray-400"

  @spec tool_status_icon(atom()) :: String.t()
  def tool_status_icon(:pending), do: "..."
  def tool_status_icon(:running), do: "⟳"
  def tool_status_icon(:completed), do: "✓"
  def tool_status_icon(:failed), do: "✗"
  def tool_status_icon(_), do: "..."

  @spec category_label(atom()) :: String.t()
  def category_label(:czech), do: "Czech"
  def category_label(:global), do: "Global"
  def category_label(:sanctions), do: "Sanctions"
  def category_label(:eu), do: "EU"
  def category_label(:uk), do: "UK"
  def category_label(:us), do: "US"
  def category_label(:universal), do: "Universal"
  def category_label(cat), do: cat |> to_string() |> String.capitalize()

  @spec format_datetime(DateTime.t() | NaiveDateTime.t() | nil) :: String.t()
  def format_datetime(nil), do: "-"

  def format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M")
  end

  def format_datetime(%NaiveDateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M")
  end

  def format_datetime(_), do: "-"

  @spec truncate_id(String.t() | nil) :: String.t()
  def truncate_id(nil), do: "-"
  def truncate_id(id) when is_binary(id), do: String.slice(id, 0..7)
  def truncate_id(_), do: "-"
end
