defmodule PrismaticWeb.OsintInvestigateLive do
  @moduledoc """
  Main OSINT investigation interface for comprehensive person investigations.

  Features:
  - Person search with advanced query parsing
  - Real-time investigation progress tracking
  - Multi-source data aggregation
  - Live results dashboard
  - Investigation management and export

  Czech-specific capabilities:
  - Political party context (e.g., "Tomio Okamura - SPD")
  - Czech legal system integration
  - Business register (obchodní rejstřík)
  - Court records (justice.cz)
  - Proper Czech name handling with diacritics
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias Prismatic.OSINT.CzechLegal.InvestigationOrchestrator
  alias Prismatic.OSINT.Investigation
  alias Prismatic.OSINT.Investigations

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to investigation updates
      PubSub.subscribe(Prismatic.PubSub, "osint:investigations")
    end

    {:ok,
     socket
     |> assign(:page_title, "OSINT Investigation")
     |> assign(:query, "")
     |> assign(:investigation, nil)
     |> assign(:investigations, list_recent_investigations())
     |> assign(:loading, false)
     |> assign(:error, nil)}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "OSINT Investigation")
    |> assign(:investigation, nil)
  end

  defp apply_action(socket, :show, %{"id" => id}) do
    case Investigations.get_investigation(id) do
      {:ok, investigation} ->
        socket
        |> assign(:page_title, "Investigation: #{investigation.target_value}")
        |> assign(:investigation, investigation)

      {:error, _} ->
        socket
        |> put_flash(:error, "Investigation not found")
        |> push_navigate(to: ~p"/osint/investigate")
    end
  end

  @impl true
  def handle_event("search", %{"query" => query}, socket) when byte_size(query) > 0 do
    # Parse query and extract person info
    parsed = parse_investigation_query(query)

    # Create investigation
    investigation_params = %{
      investigation_id: generate_investigation_id(),
      target_name: parsed.name,
      investigation_type: "comprehensive",
      target_location: parsed.location,
      status: "pending",
      started_at: DateTime.utc_now(),
      metadata: %{
        original_query: query,
        political_party: parsed.political_party,
        context: parsed.context,
        sources: [
          "czech_commercial_register",
          "czech_courts",
          "czech_isir",
          "czech_executors",
          "media_mentions",
          "social_media"
        ]
      }
    }

    case Investigations.create_investigation(investigation_params) do
      {:ok, investigation} ->
        # Start investigation orchestration
        start_investigation(investigation)

        {:noreply,
         socket
         |> assign(:investigation, investigation)
         |> assign(:loading, true)
         |> push_navigate(to: ~p"/osint/investigate/#{investigation.id}")}

      {:error, changeset} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to create investigation: #{inspect(changeset.errors)}")
         |> assign(:error, changeset)}
    end
  end

  def handle_event("search", _params, socket) do
    {:noreply, put_flash(socket, :error, "Please enter a search query")}
  end

  def handle_event("stop_investigation", %{"id" => id}, socket) do
    case Investigations.get_investigation(id) do
      {:ok, investigation} ->
        {:ok, updated} =
          Investigations.update_investigation(investigation, %{
            status: "cancelled",
            completed_at: DateTime.utc_now()
          })

        {:noreply,
         socket
         |> assign(:investigation, updated)
         |> put_flash(:info, "Investigation stopped")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Investigation not found")}
    end
  end

  def handle_event("export_investigation", %{"id" => id, "format" => format}, socket) do
    case Investigations.get_investigation(id) do
      {:ok, investigation} ->
        # Generate export in requested format
        export_data = generate_export(investigation, format)

        {:noreply,
         push_event(socket, "download", %{
           filename: "investigation_#{investigation.investigation_id}.#{format}",
           content: export_data,
           mime_type: export_mime_type(format)
         })}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Investigation not found")}
    end
  end

  @impl true
  def handle_info({:investigation_started, investigation_id}, socket) do
    if socket.assigns.investigation && socket.assigns.investigation.investigation_id == investigation_id do
      {:ok, updated} = Investigations.get_investigation_by_investigation_id(investigation_id)

      {:noreply, assign(socket, :investigation, updated)}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:investigation_progress, investigation_id, progress}, socket) do
    if socket.assigns.investigation && socket.assigns.investigation.investigation_id == investigation_id do
      updated_investigation =
        Map.put(
          socket.assigns.investigation,
          :metadata,
          Map.put(socket.assigns.investigation.metadata || %{}, :progress, progress)
        )

      {:noreply,
       socket
       |> assign(:investigation, updated_investigation)
       |> push_event("progress_update", progress)}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:investigation_completed, investigation_id}, socket) do
    if socket.assigns.investigation && socket.assigns.investigation.investigation_id == investigation_id do
      {:ok, updated} = Investigations.get_investigation_by_investigation_id(investigation_id)

      {:noreply,
       socket
       |> assign(:investigation, updated)
       |> assign(:loading, false)
       |> put_flash(:info, "Investigation completed successfully")}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:investigation_error, investigation_id, error}, socket) do
    if socket.assigns.investigation && socket.assigns.investigation.investigation_id == investigation_id do
      {:ok, updated} = Investigations.get_investigation_by_investigation_id(investigation_id)

      {:noreply,
       socket
       |> assign(:investigation, updated)
       |> assign(:loading, false)
       |> put_flash(:error, "Investigation failed: #{error}")}
    else
      {:noreply, socket}
    end
  end

  # Private Functions

  defp parse_investigation_query(query) do
    # Parse queries like "Tomio Okamura - SPD" or "Jan Novák Praha"
    parts = String.split(query, [" - ", ",", " v ", " z "])

    name = parts |> List.first() |> String.trim()

    # Extract political party if present
    political_party =
      if String.contains?(query, " - ") do
        parts |> Enum.at(1) |> String.trim()
      end

    # Extract location if present
    location =
      cond do
        String.contains?(query, " Praha") -> "Praha"
        String.contains?(query, " Brno") -> "Brno"
        String.contains?(query, " Ostrava") -> "Ostrava"
        true -> nil
      end

    %{
      name: name,
      political_party: political_party,
      location: location,
      context: %{
        is_politician: not is_nil(political_party),
        has_location: not is_nil(location)
      }
    }
  end

  defp generate_investigation_id do
    # Generate unique investigation ID
    Base.encode16("INV-" <> :crypto.strong_rand_bytes(8), case: :lower)
  end

  defp start_investigation(investigation) do
    # Broadcast investigation started
    PubSub.broadcast(
      Prismatic.PubSub,
      "osint:investigations",
      {:investigation_started, investigation.investigation_id}
    )

    # Start async investigation process
    Task.start(fn ->
      try do
        # Use InvestigationOrchestrator for comprehensive investigation
        case InvestigationOrchestrator.investigate(
               investigation.target_name,
               investigation.metadata
             ) do
          {:ok, results} ->
            # Update investigation with results
            {:ok, _} =
              Investigations.update_investigation(investigation, %{
                status: "completed",
                completed_at: DateTime.utc_now(),
                metadata:
                  Map.merge(investigation.metadata || %{}, %{
                    results: results,
                    completed: true
                  })
              })

            PubSub.broadcast(
              Prismatic.PubSub,
              "osint:investigations",
              {:investigation_completed, investigation.investigation_id}
            )

          {:error, reason} ->
            {:ok, _} =
              Investigations.update_investigation(investigation, %{
                status: "failed",
                completed_at: DateTime.utc_now(),
                error_message: inspect(reason)
              })

            PubSub.broadcast(
              Prismatic.PubSub,
              "osint:investigations",
              {:investigation_error, investigation.investigation_id, inspect(reason)}
            )
        end
      rescue
        e ->
          {:ok, _} =
            Investigations.update_investigation(investigation, %{
              status: "failed",
              completed_at: DateTime.utc_now(),
              error_message: Exception.format(:error, e, __STACKTRACE__)
            })

          PubSub.broadcast(
            Prismatic.PubSub,
            "osint:investigations",
            {:investigation_error, investigation.investigation_id, Exception.message(e)}
          )
      end
    end)
  end

  defp list_recent_investigations do
    case Investigations.list_investigations(limit: 10, order_by: [desc: :inserted_at]) do
      {:ok, investigations} -> investigations
      {:error, _} -> []
    end
  end

  defp generate_export(investigation, "json") do
    Jason.encode!(investigation, pretty: true)
  end

  defp generate_export(investigation, "csv") do
    # Generate CSV export
    headers = "ID,Target Name,Type,Status,Started At,Completed At\n"

    row =
      "#{investigation.investigation_id},#{investigation.target_name},#{investigation.investigation_type},#{investigation.status},#{investigation.started_at},#{investigation.completed_at}\n"

    headers <> row
  end

  defp generate_export(investigation, "pdf") do
    # TODO: Implement PDF export
    "PDF export not yet implemented"
  end

  defp export_mime_type("json"), do: "application/json"
  defp export_mime_type("csv"), do: "text/csv"
  defp export_mime_type("pdf"), do: "application/pdf"
  defp export_mime_type(_), do: "application/octet-stream"

  # Template Helper Functions

  defp format_datetime(nil), do: "N/A"

  defp format_datetime(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  end

  defp status_badge_class("pending"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_badge_class("running"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp status_badge_class("completed"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp status_badge_class("failed"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp status_badge_class("cancelled"), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"

  defp status_icon("pending"), do: raw("⏳")
  defp status_icon("running"), do: raw("🔄")
  defp status_icon("completed"), do: raw("✅")
  defp status_icon("failed"), do: raw("❌")
  defp status_icon("cancelled"), do: raw("⛔")
  defp status_icon(_), do: raw("❓")

  defp format_source_name("czech_commercial_register"), do: "Czech Commercial Register"
  defp format_source_name("czech_courts"), do: "Czech Court Records"
  defp format_source_name("czech_isir"), do: "ISIR Insolvency Register"
  defp format_source_name("czech_executors"), do: "Czech Executors Registry"
  defp format_source_name("media_mentions"), do: "Media Mentions & News"
  defp format_source_name("social_media"), do: "Social Media Profiles"
  defp format_source_name(source), do: source |> String.replace("_", " ") |> String.capitalize()
end
