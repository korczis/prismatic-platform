defmodule PrismaticWeb.Intelligence.FusionLive do
  @moduledoc """
  Intelligence Fusion MVP - Unified workflow orchestration dashboard.

  Coordinates intelligence gathering across three integrated systems:
  1. OSINT Toolbox - 127 intelligence tools execution
  2. DD Pipeline - Entity loading and enrichment
  3. Academy - Case generation from findings

  Features real-time workflow orchestration with cross-system session management,
  evidence chain visualization, and unified progress tracking.

  Route: /intelligence/fusion

  The OSINT tool list comes from `PrismaticOsintCore.ToolRegistry`, which is dormant
  unless `prismatic_osint_core` auto-starts it. It is read through
  `PrismaticOsintCore.ToolRegistry.Guard`: when the registry is not running or exits
  mid-call, the page shows "OSINT tool catalogue unavailable" and refuses to start a
  workflow, instead of answering 500 or running one with no tools (GitLab #2114).
  """

  use PrismaticWeb, :live_view

  alias PrismaticOsintCore.ToolRegistry.Guard, as: ToolRegistryGuard
  alias PrismaticWeb.Components.ToolCatalogueUnavailable

  require Logger

  @refresh_interval_ms 2_000
  @max_concurrent_tools 10

  @entity_types [
    %{key: :company, label: "Company", icon: "hero-building-office", fields: [:name, :domain, :registration_id]},
    %{key: :person, label: "Person", icon: "hero-user", fields: [:name, :email, :phone]},
    %{key: :domain, label: "Domain", icon: "hero-globe-alt", fields: [:domain, :subdomain]},
    %{key: :ip, label: "IP Address", icon: "hero-server", fields: [:ip_address, :cidr]},
    %{key: :email, label: "Email", icon: "hero-envelope", fields: [:email_address, :domain]}
  ]

  @workflow_stages [
    %{key: :input, label: "Entity Input", description: "Define target entity and scope"},
    %{key: :osint, label: "OSINT Execution", description: "Intelligence gathering across 157 tools"},
    %{key: :enrichment, label: "DD Enrichment", description: "Entity loading and data normalization"},
    %{key: :analysis, label: "Academy Analysis", description: "Case generation and learning creation"},
    %{key: :synthesis, label: "Evidence Synthesis", description: "Cross-system findings integration"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    session_id = generate_session_id()

    if connected?(socket) do
      # Subscribe to all cross-system PubSub topics
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "intelligence:fusion:#{session_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:execution:#{session_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "dd:pipeline:#{session_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "academy:generation:#{session_id}")

      :timer.send_interval(@refresh_interval_ms, :refresh_status)
    end

    socket =
      socket
      |> assign(:page_title, "Intelligence Fusion")
      |> assign(:session_id, session_id)
      |> assign(:entity_types, @entity_types)
      |> assign(:workflow_stages, @workflow_stages)
      |> assign(:current_stage, :input)
      |> assign(:entity_form, %{})
      |> assign(:selected_entity_type, :company)
      |> assign(:workflow_active, false)
      |> assign(:total_progress, 0)
      |> assign(:error_message, nil)
      # OSINT state
      |> assign(:osint_tools, [])
      |> assign(:tool_catalogue_error, nil)
      |> assign(:osint_executions, %{})
      |> assign(:osint_results, %{})
      |> assign(:osint_progress, 0)
      |> assign(:osint_completed, 0)
      |> assign(:osint_failed, 0)
      # DD state
      |> assign(:dd_entities, [])
      |> assign(:dd_progress, 0)
      |> assign(:dd_status, :idle)
      # Academy state
      |> assign(:academy_cases, [])
      |> assign(:academy_progress, 0)
      |> assign(:academy_status, :idle)
      # Evidence chain
      |> assign(:evidence_chain, [])
      |> assign(:session_metadata, %{started_at: DateTime.utc_now()})
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  # The catalogue is read at mount; while it is unavailable, a submit reads it again
  # first, so a registry that has started since then is used without a reload.
  def handle_event("start_workflow", params, %{assigns: %{tool_catalogue_error: reason}} = socket)
      when not is_nil(reason) do
    socket = load_initial_data(socket)

    case socket.assigns.tool_catalogue_error do
      nil ->
        handle_event("start_workflow", params, socket)

      reason ->
        message = "OSINT tool catalogue unavailable: " <> ToolRegistryGuard.describe(reason)
        {:noreply, put_flash(socket, :error, message)}
    end
  end

  def handle_event("start_workflow", %{"entity" => entity_params}, socket) do
    if validate_entity_form(entity_params, socket.assigns.selected_entity_type) do
      socket =
        socket
        |> assign(:entity_form, entity_params)
        |> assign(:workflow_active, true)
        |> assign(:current_stage, :osint)
        |> assign(:error_message, nil)
        |> start_osint_execution()

      {:noreply, socket}
    else
      {:noreply, put_flash(socket, :error, "Please fill in all required fields")}
    end
  end

  @impl true
  def handle_event("select_entity_type", %{"type" => type}, socket) do
    entity_type = String.to_existing_atom(type)

    socket =
      socket
      |> assign(:selected_entity_type, entity_type)
      |> assign(:entity_form, %{})

    {:noreply, socket}
  end

  @impl true
  def handle_event("reset_workflow", _params, socket) do
    new_session_id = generate_session_id()

    socket =
      socket
      |> assign(:session_id, new_session_id)
      |> assign(:workflow_active, false)
      |> assign(:current_stage, :input)
      |> assign(:entity_form, %{})
      |> assign(:osint_executions, %{})
      |> assign(:osint_results, %{})
      |> assign(:osint_progress, 0)
      |> assign(:osint_completed, 0)
      |> assign(:osint_failed, 0)
      |> assign(:dd_entities, [])
      |> assign(:dd_progress, 0)
      |> assign(:dd_status, :idle)
      |> assign(:academy_cases, [])
      |> assign(:academy_progress, 0)
      |> assign(:academy_status, :idle)
      |> assign(:evidence_chain, [])
      |> assign(:total_progress, 0)
      |> assign(:error_message, nil)

    {:noreply, socket}
  end

  @impl true
  def handle_event("pause_workflow", _params, socket) do
    # Pause all active operations
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "intelligence:fusion:#{socket.assigns.session_id}",
      {:workflow_paused, socket.assigns.session_id}
    )

    {:noreply, assign(socket, :workflow_active, false)}
  end

  @impl true
  def handle_event("resume_workflow", _params, socket) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "intelligence:fusion:#{socket.assigns.session_id}",
      {:workflow_resumed, socket.assigns.session_id}
    )

    {:noreply, assign(socket, :workflow_active, true)}
  end

  @impl true
  def handle_event("export_results", _params, socket) do
    # Generate comprehensive export of all workflow results
    export_data = %{
      session_id: socket.assigns.session_id,
      entity: socket.assigns.entity_form,
      entity_type: socket.assigns.selected_entity_type,
      osint_results: socket.assigns.osint_results,
      dd_entities: socket.assigns.dd_entities,
      academy_cases: socket.assigns.academy_cases,
      evidence_chain: socket.assigns.evidence_chain,
      metadata: socket.assigns.session_metadata,
      exported_at: DateTime.utc_now()
    }

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "intelligence:fusion:#{socket.assigns.session_id}",
      {:export_generated, export_data}
    )

    {:noreply, put_flash(socket, :info, "Intelligence fusion results exported successfully")}
  end

  # PubSub event handlers

  @impl true
  def handle_info(:refresh_status, socket) do
    {:noreply, update_progress_metrics(socket)}
  end

  @impl true
  def handle_info({:osint_execution_started, tool_slug, run_id}, socket) do
    socket =
      socket
      |> put_in([:assigns, :osint_executions, tool_slug], %{
        run_id: run_id,
        status: :running,
        started_at: DateTime.utc_now(),
        progress: 0
      })
      |> update_evidence_chain(:osint_started, tool_slug)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:osint_execution_progress, tool_slug, progress}, socket) do
    socket = put_in(socket, [:assigns, :osint_executions, tool_slug, :progress], progress)
    {:noreply, update_osint_progress(socket)}
  end

  @impl true
  def handle_info({:osint_execution_complete, tool_slug, results}, socket) do
    socket =
      socket
      |> put_in([:assigns, :osint_executions, tool_slug, :status], :completed)
      |> put_in([:assigns, :osint_results, tool_slug], results)
      |> update(:osint_completed, &(&1 + 1))
      |> update_evidence_chain(:osint_completed, tool_slug)
      |> maybe_start_dd_enrichment()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:osint_execution_failed, tool_slug, error}, socket) do
    socket =
      socket
      |> put_in([:assigns, :osint_executions, tool_slug, :status], :failed)
      |> put_in([:assigns, :osint_executions, tool_slug, :error], error)
      |> update(:osint_failed, &(&1 + 1))
      |> update_evidence_chain(:osint_failed, tool_slug)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:dd_pipeline_started, entity_data}, socket) do
    socket =
      socket
      |> assign(:dd_status, :running)
      |> assign(:current_stage, :enrichment)
      |> update_evidence_chain(:dd_started, entity_data)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:dd_pipeline_progress, progress}, socket) do
    {:noreply, assign(socket, :dd_progress, progress)}
  end

  @impl true
  def handle_info({:dd_pipeline_complete, entities}, socket) do
    socket =
      socket
      |> assign(:dd_status, :completed)
      |> assign(:dd_entities, entities)
      |> assign(:current_stage, :analysis)
      |> update_evidence_chain(:dd_completed, entities)
      |> start_academy_generation()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:academy_generation_started, case_template}, socket) do
    socket =
      socket
      |> assign(:academy_status, :running)
      |> update_evidence_chain(:academy_started, case_template)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:academy_generation_progress, progress}, socket) do
    {:noreply, assign(socket, :academy_progress, progress)}
  end

  @impl true
  def handle_info({:academy_generation_complete, cases}, socket) do
    socket =
      socket
      |> assign(:academy_status, :completed)
      |> assign(:academy_cases, cases)
      |> assign(:current_stage, :synthesis)
      |> update_evidence_chain(:academy_completed, cases)
      |> finalize_workflow()

    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # Private functions

  # A registry that is not running, or exits mid-call, leaves :tool_catalogue_error
  # set: the page shows the catalogue as unavailable rather than as empty.
  defp load_initial_data(socket) do
    case ToolRegistryGuard.list_tools() do
      {:ok, tools} ->
        socket
        |> assign(:osint_tools, format_osint_tools(tools))
        |> assign(:tool_catalogue_error, nil)

      {:error, reason} ->
        Logger.info("[FusionLive] OSINT tool catalogue unavailable: #{inspect(reason)}")

        socket
        |> assign(:osint_tools, [])
        |> assign(:tool_catalogue_error, reason)
    end
  end

  defp format_osint_tools(tools) do
    tools
    |> Enum.map(fn {_module, config} ->
      %{
        slug: config.slug,
        name: config.name,
        category: config.category,
        description: Map.get(config, :description, ""),
        requires_auth: Map.get(config, :requires_auth, false),
        priority: get_tool_priority(config.category, config.slug)
      }
    end)
    |> Enum.sort_by(& &1.priority)
  end

  defp get_tool_priority(:czech, _), do: 1

  defp get_tool_priority(:global, slug) do
    # Prioritize key global tools
    priority_tools = ~w(shodan virustotal hunter-io haveibeenpwned)
    if slug in priority_tools, do: 2, else: 4
  end

  defp get_tool_priority(:sanctions, _), do: 3
  defp get_tool_priority(_, _), do: 5

  defp validate_entity_form(params, entity_type) do
    required_fields = get_required_fields(entity_type)

    Enum.all?(required_fields, fn field ->
      value = Map.get(params, to_string(field))
      value && String.trim(value) != ""
    end)
  end

  defp get_required_fields(entity_type) do
    entity_config = Enum.find(@entity_types, &(&1.key == entity_type))
    entity_config.fields
  end

  defp start_osint_execution(socket) do
    # Select top priority tools for the entity type
    selected_tools = select_tools_for_entity(socket.assigns.osint_tools, socket.assigns.selected_entity_type)

    # Limit concurrent executions
    tools_to_execute = Enum.take(selected_tools, @max_concurrent_tools)

    # Start OSINT tool executions
    Enum.each(tools_to_execute, fn tool ->
      start_tool_execution(tool, socket.assigns.entity_form, socket.assigns.session_id)
    end)

    socket
    |> assign(:osint_progress, 0)
    |> assign(:osint_completed, 0)
    |> assign(:osint_failed, 0)
    |> update_evidence_chain(:workflow_started, %{
      entity_type: socket.assigns.selected_entity_type,
      entity_data: socket.assigns.entity_form,
      tools_count: length(tools_to_execute)
    })
  end

  defp select_tools_for_entity(tools, entity_type) do
    # Select relevant tools based on entity type
    tools
    |> Enum.filter(&tool_supports_entity?(&1, entity_type))
    |> Enum.sort_by(& &1.priority)
  end

  defp tool_supports_entity?(tool, :company) do
    # Company investigations: prioritize business registries, financial tools
    tool.category in [:czech, :global, :sanctions] and
      not String.contains?(tool.slug, ["personal", "email", "social"])
  end

  defp tool_supports_entity?(tool, :person) do
    # Person investigations: prioritize social media, personal data tools
    tool.category in [:global, :sanctions] and
      not String.contains?(tool.slug, ["domain", "ip", "technical"])
  end

  defp tool_supports_entity?(tool, :domain) do
    # Domain investigations: prioritize technical tools
    tool.category in [:global] and
      String.contains?(tool.slug, ["domain", "dns", "whois", "certificate"])
  end

  defp tool_supports_entity?(tool, :ip) do
    # IP investigations: prioritize network tools
    tool.category in [:global] and
      String.contains?(tool.slug, ["ip", "network", "geolocation", "reputation"])
  end

  defp tool_supports_entity?(tool, :email) do
    # Email investigations: prioritize communication tools
    tool.category in [:global] and
      String.contains?(tool.slug, ["email", "breach", "social"])
  end

  defp start_tool_execution(tool, entity_data, session_id) do
    # Mock tool execution - in real implementation this would call the actual OSINT tools
    Task.start(fn ->
      # Simulate tool execution with progress updates
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "osint:execution:#{session_id}",
        {:osint_execution_started, tool.slug, "run_#{:rand.uniform(10_000)}"}
      )

      # Broadcast progress updates (simulation, non-blocking)
      for progress <- [25, 50, 75, 100] do
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "osint:execution:#{session_id}",
          {:osint_execution_progress, tool.slug, progress}
        )
      end

      # Simulate completion with mock results
      results = generate_mock_results(tool, entity_data)

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "osint:execution:#{session_id}",
        {:osint_execution_complete, tool.slug, results}
      )
    end)
  end

  defp generate_mock_results(tool, entity_data) do
    %{
      tool: tool.slug,
      status: "success",
      findings: [
        %{
          type: "entity_match",
          confidence: 0.85 + :rand.uniform() * 0.15,
          data: entity_data,
          source: tool.name,
          timestamp: DateTime.utc_now()
        }
      ],
      metadata: %{
        execution_time: :rand.uniform(3000) + 500,
        data_sources: 1 + :rand.uniform(3)
      }
    }
  end

  defp maybe_start_dd_enrichment(socket) do
    total_tools = map_size(socket.assigns.osint_executions)
    completed = socket.assigns.osint_completed + socket.assigns.osint_failed

    if completed >= total_tools and completed > 0 do
      # All OSINT tools completed, start DD enrichment
      entity_data = build_dd_entity_data(socket.assigns.osint_results, socket.assigns.entity_form)

      Task.start(fn ->
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "dd:pipeline:#{socket.assigns.session_id}",
          {:dd_pipeline_started, entity_data}
        )

        # Broadcast DD pipeline progress (simulation, non-blocking)
        for progress <- [20, 40, 60, 80, 100] do
          Phoenix.PubSub.broadcast(
            Prismatic.PubSub,
            "dd:pipeline:#{socket.assigns.session_id}",
            {:dd_pipeline_progress, progress}
          )
        end

        # Generate enriched entities
        enriched_entities = [
          %{
            id: generate_entity_id(),
            type: socket.assigns.selected_entity_type,
            primary_data: socket.assigns.entity_form,
            enriched_data: aggregate_osint_findings(socket.assigns.osint_results),
            confidence_score: calculate_confidence_score(socket.assigns.osint_results),
            created_at: DateTime.utc_now()
          }
        ]

        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "dd:pipeline:#{socket.assigns.session_id}",
          {:dd_pipeline_complete, enriched_entities}
        )
      end)

      socket
    else
      socket
    end
  end

  defp start_academy_generation(socket) do
    Task.start(fn ->
      case_template = %{
        title:
          "Intelligence Fusion Case: #{format_entity_title(socket.assigns.entity_form, socket.assigns.selected_entity_type)}",
        difficulty: :intermediate,
        estimated_duration: 45,
        category: :osint
      }

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "academy:generation:#{socket.assigns.session_id}",
        {:academy_generation_started, case_template}
      )

      # Broadcast case generation progress (simulation, non-blocking)
      for progress <- [30, 60, 90, 100] do
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "academy:generation:#{socket.assigns.session_id}",
          {:academy_generation_progress, progress}
        )
      end

      # Generate learning cases
      generated_cases = [
        %{
          id: generate_case_id(),
          title: case_template.title,
          description: "Comprehensive intelligence case generated from OSINT findings and DD enrichment",
          difficulty: case_template.difficulty,
          estimated_duration: case_template.estimated_duration,
          category: case_template.category,
          osint_data: socket.assigns.osint_results,
          dd_data: socket.assigns.dd_entities,
          learning_objectives: generate_learning_objectives(socket.assigns.selected_entity_type),
          created_at: DateTime.utc_now()
        }
      ]

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "academy:generation:#{socket.assigns.session_id}",
        {:academy_generation_complete, generated_cases}
      )
    end)

    socket
  end

  defp finalize_workflow(socket) do
    # Calculate overall workflow metrics
    total_progress = 100
    workflow_duration = DateTime.diff(DateTime.utc_now(), socket.assigns.session_metadata.started_at)

    socket
    |> assign(:total_progress, total_progress)
    |> update(:session_metadata, &Map.put(&1, :completed_at, DateTime.utc_now()))
    |> update(:session_metadata, &Map.put(&1, :duration_seconds, workflow_duration))
    |> update_evidence_chain(:workflow_completed, %{
      duration_seconds: workflow_duration,
      osint_tools_executed: map_size(socket.assigns.osint_executions),
      osint_success_rate: calculate_success_rate(socket.assigns.osint_executions),
      dd_entities_created: length(socket.assigns.dd_entities),
      academy_cases_generated: length(socket.assigns.academy_cases)
    })
  end

  defp update_osint_progress(socket) do
    total_tools = map_size(socket.assigns.osint_executions)

    if total_tools > 0 do
      completed = socket.assigns.osint_completed + socket.assigns.osint_failed
      progress = round(completed * 100 / total_tools)
      assign(socket, :osint_progress, progress)
    else
      socket
    end
  end

  defp update_progress_metrics(socket) do
    total_progress =
      calculate_total_progress(
        socket.assigns.current_stage,
        socket.assigns.osint_progress,
        socket.assigns.dd_progress,
        socket.assigns.academy_progress
      )

    assign(socket, :total_progress, total_progress)
  end

  defp calculate_total_progress(:input, _osint, _dd, _academy), do: 0
  defp calculate_total_progress(:osint, osint, _dd, _academy), do: round(osint * 0.4)
  defp calculate_total_progress(:enrichment, _osint, dd, _academy), do: 40 + round(dd * 0.3)
  defp calculate_total_progress(:analysis, _osint, _dd, academy), do: 70 + round(academy * 0.2)
  defp calculate_total_progress(:synthesis, _osint, _dd, _academy), do: 90

  defp update_evidence_chain(socket, event_type, data) do
    evidence_entry = %{
      id: generate_evidence_id(),
      event_type: event_type,
      data: data,
      timestamp: DateTime.utc_now()
    }

    update(socket, :evidence_chain, fn chain -> [evidence_entry | chain] end)
  end

  # Utility functions

  defp generate_session_id, do: "fusion_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  defp generate_entity_id, do: "entity_#{6 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  defp generate_case_id, do: "case_#{6 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  defp generate_evidence_id, do: "evidence_#{4 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"

  defp build_dd_entity_data(osint_results, entity_form) do
    %{
      primary: entity_form,
      intelligence: osint_results,
      source: "intelligence_fusion"
    }
  end

  defp aggregate_osint_findings(osint_results) do
    osint_results
    |> Enum.flat_map(fn {_tool, results} -> Map.get(results, :findings, []) end)
    |> Enum.group_by(& &1.type)
    |> Map.new(fn {type, findings} ->
      {type,
       %{
         count: length(findings),
         avg_confidence: avg_confidence(findings),
         sources: findings |> Enum.map(& &1.source) |> Enum.uniq()
       }}
    end)
  end

  defp calculate_confidence_score(osint_results) do
    confidences =
      osint_results
      |> Enum.flat_map(fn {_tool, results} -> Map.get(results, :findings, []) end)
      |> Enum.map(& &1.confidence)

    if Enum.empty?(confidences) do
      0.0
    else
      Enum.sum(confidences) / length(confidences)
    end
  end

  defp calculate_success_rate(executions) do
    if map_size(executions) == 0 do
      0.0
    else
      successful =
        executions
        |> Map.values()
        |> Enum.count(&(&1.status == :completed))

      successful / map_size(executions)
    end
  end

  defp avg_confidence(findings) do
    if Enum.empty?(findings) do
      0.0
    else
      confidences = Enum.map(findings, & &1.confidence)
      Enum.sum(confidences) / length(confidences)
    end
  end

  defp format_entity_title(entity_data, entity_type) do
    case entity_type do
      :company -> Map.get(entity_data, "name", "Unknown Company")
      :person -> Map.get(entity_data, "name", "Unknown Person")
      :domain -> Map.get(entity_data, "domain", "Unknown Domain")
      :ip -> Map.get(entity_data, "ip_address", "Unknown IP")
      :email -> Map.get(entity_data, "email_address", "Unknown Email")
    end
  end

  defp generate_learning_objectives(entity_type) do
    base_objectives = [
      "Understand multi-source intelligence correlation techniques",
      "Practice evidence chain analysis and verification",
      "Apply confidence scoring methodologies"
    ]

    specific_objectives =
      case entity_type do
        :company ->
          [
            "Analyze corporate structure and beneficial ownership",
            "Assess business risk indicators and compliance status"
          ]

        :person ->
          [
            "Evaluate personal and professional digital footprint",
            "Identify potential risk factors and connections"
          ]

        :domain ->
          [
            "Assess technical infrastructure and security posture",
            "Analyze domain ownership and operational patterns"
          ]

        :ip ->
          [
            "Investigate network infrastructure and geolocation",
            "Analyze traffic patterns and reputation indicators"
          ]

        :email ->
          [
            "Trace communication patterns and associated accounts",
            "Assess email security and breach exposure"
          ]
      end

    base_objectives ++ specific_objectives
  end

  # Template helper functions

  defp stage_progress_class(:input, current_stage) when current_stage == :input, do: "bg-blue-600"

  defp stage_progress_class(stage, current_stage) do
    stage_order = [:input, :osint, :enrichment, :analysis, :synthesis]
    current_index = Enum.find_index(stage_order, &(&1 == current_stage))
    stage_index = Enum.find_index(stage_order, &(&1 == stage))

    cond do
      stage_index < current_index -> "bg-green-600"
      stage_index == current_index -> "bg-blue-600"
      true -> "bg-gray-600"
    end
  end

  defp format_duration(seconds) when is_integer(seconds) do
    cond do
      seconds < 60 -> "#{seconds}s"
      seconds < 3600 -> "#{div(seconds, 60)}m #{rem(seconds, 60)}s"
      true -> "#{div(seconds, 3600)}h #{div(rem(seconds, 3600), 60)}m"
    end
  end

  defp format_duration(_), do: "N/A"

  defp tool_status_class(:completed), do: "bg-green-500/10 text-green-300"
  defp tool_status_class(:failed), do: "bg-red-500/10 text-red-300"
  defp tool_status_class(:running), do: "bg-blue-500/10 text-blue-300"
  defp tool_status_class(_), do: "bg-gray-500/10 text-gray-300"

  defp entity_type_icon_path(:company),
    do:
      "M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"

  defp entity_type_icon_path(:person), do: "M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"

  defp entity_type_icon_path(:domain),
    do:
      "M21 12a9 9 0 01-9 9m9-9a9 9 0 00-9-9m9 9H3m9 9a9 9 0 01-9-9m9 9c1.657 0 3-4.03 3-9s-1.343-9-3-9m0 18c-1.657 0-3-4.03-3-9s1.343-9 3-9m-9 9a9 9 0 019-9"

  defp entity_type_icon_path(:ip),
    do:
      "M5 12h14M5 12a2 2 0 01-2-2V6a2 2 0 012-2h14a2 2 0 012 2v4a2 2 0 01-2 2M5 12a2 2 0 00-2 2v4a2 2 0 002 2h14a2 2 0 002-2v-4a2 2 0 00-2-2m-2-4h.01M17 16h.01"

  defp entity_type_icon_path(:email),
    do: "M3 8l7.89 4.26a2 2 0 002.22 0L21 8M5 19h14a2 2 0 002-2V7a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z"

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-white">
      <!-- Header -->
      <div class="bg-gray-900 border-b border-gray-800">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between items-center py-6">
            <div>
              <h1 class="text-3xl font-bold text-white">Intelligence Fusion</h1>
              <p class="mt-2 text-sm text-gray-400">
                Unified OSINT → DD → Academy workflow orchestration
              </p>
            </div>
            <div class="flex items-center gap-4">
              <%= if @workflow_active do %>
                <button
                  phx-click="pause_workflow"
                  class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-yellow-600 hover:bg-yellow-700"
                >
                  <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M10 9v6m4-6v6m7-3a9 9 0 11-18 0 9 9 0 0118 0z"
                    />
                  </svg>
                  Pause
                </button>
                <button
                  phx-click="export_results"
                  class="inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-300 bg-transparent hover:bg-gray-800"
                >
                  <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                    />
                  </svg>
                  Export
                </button>
              <% else %>
                <%= if @current_stage != :input do %>
                  <button
                    phx-click="resume_workflow"
                    class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700"
                  >
                    <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"
                      />
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                      />
                    </svg>
                    Resume
                  </button>
                <% end %>
              <% end %>
              <button
                phx-click="reset_workflow"
                class="inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-300 bg-transparent hover:bg-gray-800"
              >
                <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
                Reset
              </button>
            </div>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Workflow Progress -->
        <div class="mb-8">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-lg font-medium text-white">Workflow Progress</h2>
            <span class="text-sm text-gray-400">Session: {@session_id}</span>
          </div>
          
    <!-- Progress Bar -->
          <div class="bg-gray-800 rounded-full h-3 mb-4">
            <div
              class="bg-gradient-to-r from-blue-600 to-green-600 h-3 rounded-full transition-all duration-300"
              style={"width: #{@total_progress}%"}
            >
            </div>
          </div>
          
    <!-- Stage Indicators -->
          <div class="flex justify-between">
            <%= for stage <- @workflow_stages do %>
              <div class="flex flex-col items-center">
                <div class={"w-3 h-3 rounded-full #{stage_progress_class(stage.key, @current_stage)} mb-2"}></div>
                <div class="text-xs text-gray-400 text-center max-w-20">
                  <div class="font-medium">{stage.label}</div>
                  <div class="text-gray-500">{stage.description}</div>
                </div>
              </div>
            <% end %>
          </div>
        </div>

        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <!-- Entity Input Panel -->
          <div class="bg-gray-900 rounded-lg shadow">
            <div class="px-6 py-4 border-b border-gray-800">
              <h3 class="text-lg font-medium text-white flex items-center">
                <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M10 6H5a2 2 0 00-2 2v9a2 2 0 002 2h14a2 2 0 002-2V8a2 2 0 00-2-2h-5m-4 0V5a2 2 0 114 0v1m-4 0a2 2 0 104 0m-5 8a2 2 0 100-4 2 2 0 000 4zm0 0c1.306 0 2.417.835 2.83 2M9 14a3.001 3.001 0 00-6 0m6 0a3.001 3.001 0 016 0"
                  />
                </svg>
                Entity Input
              </h3>
            </div>
            <div class="p-6">
              <%= if @tool_catalogue_error do %>
                <ToolCatalogueUnavailable.notice
                  id="fusion-tool-catalogue-unavailable"
                  reason={@tool_catalogue_error}
                  class="mb-6"
                />
              <% end %>
              <%= if @current_stage == :input do %>
                <!-- Entity Type Selection -->
                <div class="mb-6">
                  <label class="block text-sm font-medium text-gray-300 mb-3">Entity Type</label>
                  <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
                    <%= for entity_type <- @entity_types do %>
                      <button
                        phx-click="select_entity_type"
                        phx-value-type={entity_type.key}
                        class={"p-3 rounded-lg border-2 text-left transition-all #{if @selected_entity_type == entity_type.key, do: "border-blue-600 bg-blue-900/20", else: "border-gray-700 bg-gray-800 hover:border-gray-600"}"}
                      >
                        <div class="flex items-center">
                          <svg class="w-5 h-5 mr-2 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d={entity_type_icon_path(entity_type.key)}
                            />
                          </svg>
                          <span class="text-sm font-medium text-white">{entity_type.label}</span>
                        </div>
                      </button>
                    <% end %>
                  </div>
                </div>
                
    <!-- Entity Form -->
                <form phx-submit="start_workflow">
                  <%= for field <- get_required_fields(@selected_entity_type) do %>
                    <div class="mb-4">
                      <label class="block text-sm font-medium text-gray-300 mb-2">
                        {String.capitalize(to_string(field))}
                      </label>
                      <input
                        type="text"
                        name={"entity[#{field}]"}
                        value={Map.get(@entity_form, to_string(field), "")}
                        class="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-md text-white placeholder-gray-400 focus:outline-none focus:ring-4 focus:ring-blue-600 focus:border-transparent"
                        placeholder={"Enter #{String.replace(to_string(field), "_", " ")}"}
                        required
                      />
                    </div>
                  <% end %>

                  <button
                    type="submit"
                    disabled={@workflow_active}
                    class="w-full flex justify-center py-2 px-4 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-blue-500 disabled:opacity-50 disabled:cursor-not-allowed"
                  >
                    <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"
                      />
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                      />
                    </svg>
                    Start Intelligence Fusion
                  </button>
                </form>
              <% else %>
                <!-- Entity Summary -->
                <div class="bg-gray-800 rounded-lg p-4">
                  <div class="flex items-center mb-3">
                    <svg class="w-5 h-5 mr-2 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d={entity_type_icon_path(@selected_entity_type)}
                      />
                    </svg>
                    <span class="text-sm font-medium text-blue-400">
                      {String.upcase(to_string(@selected_entity_type))}
                    </span>
                  </div>
                  <%= for {field, value} <- @entity_form do %>
                    <div class="flex justify-between py-1">
                      <span class="text-sm text-gray-400">{String.capitalize(field)}:</span>
                      <span class="text-sm text-white">{value}</span>
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- OSINT Execution Grid -->
          <div class="bg-gray-900 rounded-lg shadow">
            <div class="px-6 py-4 border-b border-gray-800">
              <h3 class="text-lg font-medium text-white flex items-center">
                <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                  />
                </svg>
                OSINT Execution
                <%= if map_size(@osint_executions) > 0 do %>
                  <span class="ml-2 text-sm text-gray-400">
                    ({@osint_completed + @osint_failed}/{map_size(@osint_executions)})
                  </span>
                <% end %>
              </h3>
            </div>
            <div class="p-6">
              <%= if map_size(@osint_executions) > 0 do %>
                <!-- Progress Bar -->
                <div class="mb-4">
                  <div class="bg-gray-800 rounded-full h-2">
                    <div
                      class="bg-blue-600 h-2 rounded-full transition-all duration-300"
                      style={"width: #{@osint_progress}%"}
                    >
                    </div>
                  </div>
                  <div class="flex justify-between text-xs text-gray-400 mt-1">
                    <span>Progress: {@osint_progress}%</span>
                    <span>Success: {@osint_completed} | Failed: {@osint_failed}</span>
                  </div>
                </div>
                
    <!-- Tool Execution Status -->
                <div class="space-y-3 max-h-64 overflow-y-auto">
                  <%= for {tool_slug, execution} <- @osint_executions do %>
                    <div class="bg-gray-800 rounded-lg p-3">
                      <div class="flex justify-between items-start mb-2">
                        <span class="text-sm font-medium text-white">{tool_slug}</span>
                        <span class={"px-2 py-1 rounded-full text-xs font-medium #{tool_status_class(execution.status)}"}>
                          {String.upcase(to_string(execution.status))}
                        </span>
                      </div>
                      <%= if execution.status == :running do %>
                        <div class="bg-gray-700 rounded-full h-1">
                          <div
                            class="bg-blue-500 h-1 rounded-full transition-all duration-300"
                            style={"width: #{execution.progress}%"}
                          >
                          </div>
                        </div>
                      <% end %>
                      <%= if Map.has_key?(execution, :error) do %>
                        <div class="text-xs text-red-400 mt-1">{execution.error}</div>
                      <% end %>
                    </div>
                  <% end %>
                </div>
              <% else %>
                <div class="text-center py-8">
                  <svg class="w-8 h-8 mx-auto text-gray-600 mb-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
                    />
                  </svg>
                  <p class="text-sm text-gray-400">OSINT tools will appear here when workflow starts</p>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Session State Panel -->
          <div class="bg-gray-900 rounded-lg shadow">
            <div class="px-6 py-4 border-b border-gray-800">
              <h3 class="text-lg font-medium text-white flex items-center">
                <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                  />
                </svg>
                Session State
              </h3>
            </div>
            <div class="p-6 space-y-4">
              <!-- DD Pipeline Status -->
              <div class="bg-gray-800 rounded-lg p-4">
                <div class="flex justify-between items-center mb-2">
                  <span class="text-sm font-medium text-white">DD Pipeline</span>
                  <span class={"px-2 py-1 rounded-full text-xs font-medium #{tool_status_class(@dd_status)}"}>
                    {String.upcase(to_string(@dd_status))}
                  </span>
                </div>
                <%= if @dd_status == :running do %>
                  <div class="bg-gray-700 rounded-full h-2">
                    <div
                      class="bg-green-600 h-2 rounded-full transition-all duration-300"
                      style={"width: #{@dd_progress}%"}
                    >
                    </div>
                  </div>
                <% end %>
                <%= if @dd_entities != [] do %>
                  <div class="text-xs text-green-400 mt-2">
                    {length(@dd_entities)} entities created
                  </div>
                <% end %>
              </div>
              
    <!-- Academy Generation Status -->
              <div class="bg-gray-800 rounded-lg p-4">
                <div class="flex justify-between items-center mb-2">
                  <span class="text-sm font-medium text-white">Academy Cases</span>
                  <span class={"px-2 py-1 rounded-full text-xs font-medium #{tool_status_class(@academy_status)}"}>
                    {String.upcase(to_string(@academy_status))}
                  </span>
                </div>
                <%= if @academy_status == :running do %>
                  <div class="bg-gray-700 rounded-full h-2">
                    <div
                      class="bg-purple-600 h-2 rounded-full transition-all duration-300"
                      style={"width: #{@academy_progress}%"}
                    >
                    </div>
                  </div>
                <% end %>
                <%= if @academy_cases != [] do %>
                  <div class="text-xs text-purple-400 mt-2">
                    {length(@academy_cases)} cases generated
                  </div>
                <% end %>
              </div>
              
    <!-- Session Metadata -->
              <div class="bg-gray-800 rounded-lg p-4">
                <div class="text-sm font-medium text-white mb-2">Session Info</div>
                <div class="space-y-1 text-xs text-gray-400">
                  <div>Started: {Calendar.strftime(@session_metadata.started_at, "%H:%M:%S")}</div>
                  <%= if Map.has_key?(@session_metadata, :duration_seconds) do %>
                    <div>Duration: {format_duration(@session_metadata.duration_seconds)}</div>
                  <% end %>
                  <div>Stage: {String.capitalize(to_string(@current_stage))}</div>
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Evidence Chain Visualization -->
        <%= if @evidence_chain != [] do %>
          <div class="mt-8 bg-gray-900 rounded-lg shadow">
            <div class="px-6 py-4 border-b border-gray-800">
              <h3 class="text-lg font-medium text-white flex items-center">
                <svg class="w-5 h-5 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.102m0-9.052a4 4 0 015.656 0l4 4a4 4 0 11-5.656 5.656L13 13"
                  />
                </svg>
                Evidence Chain
              </h3>
            </div>
            <div class="p-6">
              <div class="space-y-3 max-h-64 overflow-y-auto">
                <%= for evidence <- Enum.reverse(@evidence_chain) do %>
                  <div class="flex items-start space-x-3 bg-gray-800 rounded-lg p-3">
                    <div class="flex-shrink-0 w-2 h-2 bg-blue-600 rounded-full mt-2"></div>
                    <div class="flex-1 min-w-0">
                      <div class="text-sm font-medium text-white">
                        {String.replace(to_string(evidence.event_type), "_", " ") |> String.capitalize()}
                      </div>
                      <div class="text-xs text-gray-400">
                        {Calendar.strftime(evidence.timestamp, "%H:%M:%S")}
                      </div>
                      <%= if is_binary(evidence.data) do %>
                        <div class="text-xs text-gray-300 mt-1">{evidence.data}</div>
                      <% end %>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- Error Display -->
        <%= if @error_message do %>
          <div class="mt-4 bg-red-900 border border-red-800 rounded-lg p-4">
            <div class="flex">
              <svg class="w-5 h-5 text-red-400 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.34 16.5c-.77.833.192 2.5 1.732 2.5z"
                />
              </svg>
              <div class="text-sm text-red-300">{@error_message}</div>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end
end
