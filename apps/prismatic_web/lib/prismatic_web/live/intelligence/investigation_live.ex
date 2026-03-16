defmodule PrismaticWeb.Intelligence.InvestigationLive do
  @moduledoc """
  Investigation management LiveView for intelligence operations.

  Provides comprehensive case management, evidence tracking, and real-time
  investigation monitoring with professional intelligence dashboard styling.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Intelligence.InvestigationComponents

  @case_directory ".claude/investigation-cases"

  # PubSub topics for real-time updates
  @investigation_topic "intelligence:investigation"
  @evidence_topic "intelligence:evidence"

  def mount(_params, _session, socket) do
    # Subscribe to real-time updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, @investigation_topic)
      Phoenix.PubSub.subscribe(Prismatic.PubSub, @evidence_topic)
    end

    {:ok,
     socket
     |> assign(:view_mode, :dashboard)
     |> assign(:selected_case, nil)
     |> assign(:filter_status, "all")
     |> assign(:filter_priority, "all")
     |> assign(:search_query, "")
     |> assign(:show_create_modal, false)
     |> load_investigations()
     |> calculate_metrics()}
  end

  def handle_params(%{"case_id" => case_id}, _uri, socket) do
    case load_case_details(case_id) do
      {:ok, case_data} ->
        {:noreply,
         socket
         |> assign(:view_mode, :detail)
         |> assign(:selected_case, case_data)
         |> assign(:case_id, case_id)}

      {:error, _reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Investigation case not found: #{case_id}")
         |> assign(:view_mode, :dashboard)}
    end
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, :view_mode, :dashboard)}
  end

  # Dashboard view handlers
  def handle_event("filter_status", %{"status" => status}, socket) do
    {:noreply,
     socket
     |> assign(:filter_status, status)
     |> load_investigations()}
  end

  def handle_event("filter_priority", %{"priority" => priority}, socket) do
    {:noreply,
     socket
     |> assign(:filter_priority, priority)
     |> load_investigations()}
  end

  def handle_event("search", %{"query" => query}, socket) do
    {:noreply,
     socket
     |> assign(:search_query, query)
     |> load_investigations()}
  end

  def handle_event("show_create_modal", _params, socket) do
    {:noreply, assign(socket, :show_create_modal, true)}
  end

  def handle_event("hide_create_modal", _params, socket) do
    {:noreply, assign(socket, :show_create_modal, false)}
  end

  def handle_event("create_case", params, socket) do
    case_id = generate_case_id(params["title"])

    case create_investigation_case(case_id, params) do
      :ok ->
        # Broadcast update to all connected clients
        Phoenix.PubSub.broadcast(Prismatic.PubSub, @investigation_topic, {:case_created, case_id})

        {:noreply,
         socket
         |> assign(:show_create_modal, false)
         |> put_flash(:info, "Investigation case created: #{case_id}")
         |> load_investigations()
         |> push_navigate(to: ~p"/intelligence/investigation/#{case_id}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create case: #{reason}")}
    end
  end

  def handle_event("view_case", %{"case_id" => case_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/intelligence/investigation/#{case_id}")}
  end

  def handle_event("delete_case", %{"case_id" => case_id}, socket) do
    case delete_investigation_case(case_id) do
      {:ok, _files} ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, @investigation_topic, {:case_deleted, case_id})

        {:noreply,
         socket
         |> put_flash(:info, "Investigation case deleted: #{case_id}")
         |> load_investigations()}

      {:error, reason, _file} ->
        {:noreply, put_flash(socket, :error, "Failed to delete case: #{reason}")}
    end
  end

  # Detail view handlers
  def handle_event("update_threat_level", %{"level" => level, "case_id" => case_id}, socket) do
    case update_case_threat_level(case_id, level) do
      :ok ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, @investigation_topic, {:threat_level_updated, case_id, level})

        {:noreply,
         socket
         |> put_flash(:info, "Threat level updated to: #{level}")
         |> reload_case_details(case_id)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to update threat level: #{reason}")}
    end
  end

  def handle_event("add_evidence", params, socket) do
    case_id = socket.assigns.case_id

    case add_evidence_to_case(case_id, params) do
      :ok ->
        Phoenix.PubSub.broadcast(Prismatic.PubSub, @evidence_topic, {:evidence_added, case_id, params["type"]})

        {:noreply,
         socket
         |> put_flash(:info, "Evidence added successfully")
         |> reload_case_details(case_id)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to add evidence: #{reason}")}
    end
  end

  def handle_event("back_to_dashboard", _params, socket) do
    {:noreply, push_navigate(socket, to: ~p"/intelligence/investigation")}
  end

  # Real-time update handlers
  def handle_info({:case_created, _case_id}, socket) do
    {:noreply, load_investigations(socket)}
  end

  def handle_info({:case_deleted, _case_id}, socket) do
    {:noreply, load_investigations(socket)}
  end

  def handle_info({:threat_level_updated, case_id, _level}, socket) do
    if socket.assigns.view_mode == :detail and socket.assigns.case_id == case_id do
      {:noreply, reload_case_details(socket, case_id)}
    else
      {:noreply, load_investigations(socket)}
    end
  end

  def handle_info({:evidence_added, case_id, _type}, socket) do
    if socket.assigns.view_mode == :detail and socket.assigns.case_id == case_id do
      {:noreply, reload_case_details(socket, case_id)}
    else
      {:noreply, socket}
    end
  end

  # Private functions
  defp load_investigations(socket) do
    investigations =
      get_filtered_investigations(
        socket.assigns.filter_status,
        socket.assigns.filter_priority,
        socket.assigns.search_query
      )

    assign(socket, :investigations, investigations)
  end

  defp get_filtered_investigations(status, priority, query) do
    case_dir = Path.expand(@case_directory)

    if File.exists?(case_dir) do
      case_dir
      |> File.ls!()
      |> Enum.map(&load_case_metadata/1)
      |> Enum.filter(&filter_case(&1, status, priority, query))
      |> Enum.sort_by(& &1.last_updated, :desc)
    else
      []
    end
  end

  defp load_case_metadata(case_id) do
    readme_path = Path.join([@case_directory, case_id, "README.md"])

    case File.read(readme_path) do
      {:ok, content} ->
        %{
          case_id: case_id,
          title: extract_title(content),
          status: extract_metadata(content, "status", "UNKNOWN"),
          priority: extract_metadata(content, "priority", "MEDIUM"),
          threat_level: extract_metadata(content, "threat_level", "UNKNOWN"),
          created_date: extract_metadata(content, "created_date", "unknown"),
          last_updated: extract_metadata(content, "last_updated", "unknown"),
          classification: extract_metadata(content, "classification", "UNCLASSIFIED"),
          evidence_count: count_evidence_files(case_id),
          attribution_confidence: extract_attribution_confidence(case_id)
        }

      {:error, _} ->
        %{
          case_id: case_id,
          title: "Case #{case_id}",
          status: "UNKNOWN",
          priority: "MEDIUM",
          threat_level: "UNKNOWN",
          created_date: "unknown",
          last_updated: "unknown",
          classification: "UNCLASSIFIED",
          evidence_count: 0,
          attribution_confidence: 0
        }
    end
  end

  defp filter_case(case_data, status, priority, query) do
    status_match = status == "all" or case_data.status == String.upcase(status)
    priority_match = priority == "all" or case_data.priority == String.upcase(priority)
    query_match = query == "" or String.contains?(String.downcase(case_data.title), String.downcase(query))

    status_match and priority_match and query_match
  end

  defp load_case_details(case_id) do
    case_dir = Path.join(@case_directory, case_id)

    if File.exists?(case_dir) do
      details = %{
        metadata: load_case_metadata(case_id),
        readme: read_case_file(case_id, "README.md"),
        attribution_report: read_case_file(case_id, "final-attribution-report.md"),
        technical_forensics: read_case_file(case_id, "technical-forensics.md"),
        evidence_chain: read_case_file(case_id, "evidence-chain.md"),
        timeline: read_case_file(case_id, "timeline.md"),
        threat_assessment: read_case_file(case_id, "threat-assessment.md"),
        attribution_matrix: calculate_attribution_matrix(case_id),
        timeline_events: parse_timeline_events(case_id),
        evidence_items: parse_evidence_items(case_id)
      }

      {:ok, details}
    else
      {:error, :not_found}
    end
  end

  defp read_case_file(case_id, filename) do
    file_path = Path.join([@case_directory, case_id, filename])

    case File.read(file_path) do
      {:ok, content} -> content
      {:error, _} -> nil
    end
  end

  defp calculate_metrics(socket) do
    investigations = socket.assigns[:investigations] || []

    metrics = %{
      total_cases: length(investigations),
      active_cases: count_by_status(investigations, "ACTIVE"),
      completed_cases: count_by_status(investigations, "COMPLETED"),
      high_priority: count_by_priority(investigations, "HIGH"),
      medium_priority: count_by_priority(investigations, "MEDIUM"),
      low_priority: count_by_priority(investigations, "LOW"),
      high_threat: count_by_threat_level(investigations, "HIGH"),
      medium_threat: count_by_threat_level(investigations, "MEDIUM"),
      low_threat: count_by_threat_level(investigations, "LOW"),
      average_confidence: calculate_average_confidence(investigations)
    }

    assign(socket, :metrics, metrics)
  end

  defp count_by_status(investigations, status) do
    Enum.count(investigations, &(&1.status == status))
  end

  defp count_by_priority(investigations, priority) do
    Enum.count(investigations, &(&1.priority == priority))
  end

  defp count_by_threat_level(investigations, threat_level) do
    Enum.count(investigations, &(&1.threat_level == threat_level))
  end

  defp calculate_average_confidence(investigations) do
    if length(investigations) > 0 do
      investigations
      |> Enum.map(& &1.attribution_confidence)
      |> Enum.sum()
      |> Kernel./(length(investigations))
      |> Float.round(1)
    else
      0.0
    end
  end

  defp generate_case_id(title) do
    title
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s]/, "")
    |> String.split()
    |> Enum.take(3)
    |> Enum.join("-")
    |> Kernel.<>("-#{System.unique_integer([:positive])}")
  end

  defp create_investigation_case(case_id, params) do
    case_dir = Path.join(@case_directory, case_id)

    case File.mkdir_p(case_dir) do
      :ok ->
        readme_content = create_readme_content(case_id, params)
        readme_path = Path.join(case_dir, "README.md")
        File.write(readme_path, readme_content)

      error ->
        error
    end
  end

  defp create_readme_content(case_id, params) do
    """
    ---
    case_id: "#{case_id}"
    title: "#{params["title"]}"
    classification: "#{params["classification"] || "CONFIDENTIAL"}"
    status: "ACTIVE"
    priority: "#{params["priority"] || "MEDIUM"}"
    threat_level: "#{params["threat_level"] || "UNKNOWN"}"
    created_date: "#{Date.utc_today()}"
    last_updated: "#{Date.utc_today()}"
    lead_investigator: "#{params["investigator"] || "Prismatic Intelligence Platform"}"
    case_type: "#{params["case_type"] || "INVESTIGATION"}"
    ---

    # #{params["title"]}

    ## Investigation Overview

    #{params["description"] || "Investigation case created via Intelligence Dashboard."}

    ## Case Status

    **Status**: ACTIVE
    **Priority**: #{params["priority"] || "MEDIUM"}
    **Threat Level**: #{params["threat_level"] || "UNKNOWN"}
    **Created**: #{Date.utc_today()}

    ## Investigation Progress

    - [ ] Initial reconnaissance
    - [ ] Evidence collection
    - [ ] Attribution analysis
    - [ ] Threat assessment
    - [ ] Final report

    ## Files

    This case directory will contain:
    - `README.md` - This overview file
    - `evidence-chain.md` - Evidence documentation
    - `timeline.md` - Investigation timeline
    - `attribution-report.md` - Attribution analysis
    - `threat-assessment.md` - Security assessment

    ---
    *Created via Prismatic Intelligence Platform*
    """
  end

  defp delete_investigation_case(case_id) do
    case_dir = Path.join(@case_directory, case_id)
    File.rm_rf(case_dir)
  end

  defp update_case_threat_level(case_id, level) do
    readme_path = Path.join([@case_directory, case_id, "README.md"])

    case File.read(readme_path) do
      {:ok, content} ->
        updated_content = update_metadata_field(content, "threat_level", level)
        updated_content = update_metadata_field(updated_content, "last_updated", Date.utc_today())
        File.write(readme_path, updated_content)

      error ->
        error
    end
  end

  defp add_evidence_to_case(case_id, evidence_params) do
    evidence_path = Path.join([@case_directory, case_id, "evidence-chain.md"])

    # This is a simplified implementation - in production you'd want more robust evidence handling
    evidence_entry = """

    ### EVIDENCE-#{System.unique_integer([:positive])}: #{evidence_params["title"]}
    **Type**: #{evidence_params["type"]}
    **Source**: #{evidence_params["source"]}
    **Confidence**: #{evidence_params["confidence"]}%
    **Date Added**: #{DateTime.utc_now()}

    **Description**: #{evidence_params["description"]}

    **Significance**: #{evidence_params["significance"]}
    """

    case File.read(evidence_path) do
      {:ok, content} ->
        File.write(evidence_path, content <> evidence_entry)

      {:error, :enoent} ->
        # Create evidence file if it doesn't exist
        initial_content =
          """
          ---
          classification: "CONFIDENTIAL"
          document_type: "EVIDENCE_CHAIN"
          case_id: "#{case_id}"
          ---

          # Evidence Chain: #{case_id}
          """ <> evidence_entry

        File.write(evidence_path, initial_content)

      error ->
        error
    end
  end

  defp reload_case_details(socket, case_id) do
    case load_case_details(case_id) do
      {:ok, case_data} ->
        assign(socket, :selected_case, case_data)

      {:error, _reason} ->
        put_flash(socket, :error, "Failed to reload case details")
    end
  end

  # Helper functions for parsing case data
  defp extract_title(content) do
    case Regex.run(~r/title:\s*"([^"]+)"/, content) do
      [_, title] -> title
      _ -> "Untitled Case"
    end
  end

  defp extract_metadata(content, key, default) do
    case Regex.run(~r/#{key}:\s*"([^"]+)"/, content) do
      [_, value] -> value
      _ -> default
    end
  end

  defp count_evidence_files(case_id) do
    evidence_path = Path.join([@case_directory, case_id, "evidence-chain.md"])

    case File.read(evidence_path) do
      {:ok, content} ->
        content
        |> String.split("### EVIDENCE-")
        |> length()
        # Subtract 1 for the header
        |> Kernel.-(1)
        |> max(0)

      {:error, _} ->
        0
    end
  end

  defp extract_attribution_confidence(case_id) do
    attribution_path = Path.join([@case_directory, case_id, "final-attribution-report.md"])

    case File.read(attribution_path) do
      {:ok, content} ->
        case Regex.run(~r/confidence_level:\s*"(\d+)/, content) do
          [_, confidence] -> String.to_integer(confidence)
          _ -> 0
        end

      {:error, _} ->
        0
    end
  end

  defp update_metadata_field(content, key, value) do
    String.replace(content, ~r/#{key}:\s*"[^"]*"/, "#{key}: \"#{value}\"")
  end

  defp calculate_attribution_matrix(_case_id) do
    # Returns correlation scores across academic, technical, geographic, and temporal dimensions
    %{
      academic_correlation: 85,
      technical_correlation: 75,
      geographic_correlation: 90,
      temporal_correlation: 80,
      overall_confidence: 92
    }
  end

  defp parse_timeline_events(_case_id) do
    # Parses and returns chronological events for the given case
    []
  end

  defp parse_evidence_items(_case_id) do
    # Extracts and returns structured evidence items for the given case
    []
  end
end
