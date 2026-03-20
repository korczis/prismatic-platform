# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticLiveIntelligence.IntelligenceStream.DDStream do
  @moduledoc """
  Real-time DD (Due Diligence) data stream monitoring.

  Monitors:
  - Entity registration changes
  - Compliance status updates
  - Ownership structure modifications
  - Financial filings
  - Sanctions list additions
  """

  use GenServer
  require Logger

  @refresh_interval 60_000  # 1 minute

  defstruct [
    :session_id,
    :entity,
    :config,
    :timer_ref,
    :last_check,
    :events_streamed,
    :tracked_entities,
    :monitoring_sources
  ]

  ## Public API

  @doc """
  Start DD stream monitoring.
  """
  @spec start_link(map()) :: GenServer.on_start()
  def start_link(config) do
    GenServer.start_link(__MODULE__, config)
  end

  ## GenServer Callbacks

  @impl true
  def init(config) do
    session_id = Map.get(config, :session_id)
    entity = Map.get(config, :entity)

    # Subscribe to DD pipeline events
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "dd:pipeline")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "dd:entity:*")

    # Start periodic monitoring
    timer_ref = Process.send_after(self(), :periodic_check, @refresh_interval)

    Logger.info("Started DD stream monitoring for session: #{session_id}")

    state = %__MODULE__{
      session_id: session_id,
      entity: entity,
      config: config,
      timer_ref: timer_ref,
      last_check: System.system_time(:millisecond),
      events_streamed: 0,
      tracked_entities: [entity.identifier],
      monitoring_sources: determine_monitoring_sources(entity)
    }

    # Trigger initial DD pipeline for entity
    trigger_initial_dd_processing(state)

    {:ok, state}
  end

  @impl true
  def handle_info(:periodic_check, state) do
    # Check for DD entity changes
    new_events = check_dd_changes(state)

    # Process and stream events
    updated_state = process_dd_events(state, new_events)

    # Schedule next check
    timer_ref = Process.send_after(self(), :periodic_check, @refresh_interval)

    Logger.debug("DD stream periodic check - #{length(new_events)} new events")

    {:noreply, %{updated_state | timer_ref: timer_ref}}
  end

  @impl true
  def handle_info({:dd_entity_created, entity_id, metadata}, state) do
    event = %{
      type: :dd_entity_created,
      entity_id: entity_id,
      metadata: metadata,
      session_id: state.session_id,
      timestamp: System.system_time(:millisecond),
      stream_type: :dd
    }

    stream_dd_event(event)

    {:noreply, %{state | events_streamed: state.events_streamed + 1}}
  end

  @impl true
  def handle_info({:dd_entity_updated, entity_id, changes}, state) do
    event = %{
      type: :dd_entity_updated,
      entity_id: entity_id,
      changes: changes,
      session_id: state.session_id,
      timestamp: System.system_time(:millisecond),
      stream_type: :dd,
      change_significance: assess_change_significance(changes)
    }

    stream_dd_event(event)

    {:noreply, %{state | events_streamed: state.events_streamed + 1}}
  end

  @impl true
  def handle_info({:dd_pipeline_completed, group, stats}, state) do
    event = %{
      type: :dd_pipeline_completed,
      group: group,
      stats: stats,
      session_id: state.session_id,
      timestamp: System.system_time(:millisecond),
      stream_type: :dd
    }

    stream_dd_event(event)

    {:noreply, state}
  end

  @impl true
  def handle_info({:sanctions_list_update, updates}, state) do
    # Check if any tracked entities are affected
    affected_entities = find_sanctions_matches(state.tracked_entities, updates)

    if length(affected_entities) > 0 do
      event = %{
        type: :sanctions_alert,
        affected_entities: affected_entities,
        updates: updates,
        session_id: state.session_id,
        timestamp: System.system_time(:millisecond),
        stream_type: :dd,
        severity: :critical
      }

      stream_dd_event(event)

      {:noreply, %{state | events_streamed: state.events_streamed + 1}}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(_message, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    if state.timer_ref, do: Process.cancel_timer(state.timer_ref)
    Logger.info("DD stream monitoring stopped: #{inspect(reason)}")
    :ok
  end

  ## Private Functions

  defp determine_monitoring_sources(entity) do
    case entity.type do
      :company -> [:commercial_register, :financial_filings, :sanctions_lists]
      :person -> [:identity_registers, :sanctions_lists, :bankruptcy_records]
      :domain -> [:whois_changes, :certificate_updates]
      _ -> [:sanctions_lists]
    end
  end

  defp trigger_initial_dd_processing(state) do
    entity = state.entity

    # Trigger DD pipeline for entity type
    case entity.type do
      :company ->
        trigger_company_dd_pipeline(entity.identifier, state.session_id)

      :person ->
        trigger_person_dd_pipeline(entity.identifier, state.session_id)

      _ ->
        trigger_generic_dd_pipeline(entity, state.session_id)
    end
  end

  defp check_dd_changes(state) do
    # Simulate checking for DD changes
    # In reality, this would query DD data sources
    simulated_events = [
      maybe_generate_entity_change(state),
      maybe_generate_ownership_change(state),
      maybe_generate_compliance_update(state),
      maybe_generate_financial_filing(state),
      maybe_generate_sanctions_check(state)
    ]

    Enum.reject(simulated_events, &is_nil/1)
  end

  defp process_dd_events(state, events) do
    Enum.each(events, &stream_dd_event/1)

    %{
      state |
      events_streamed: state.events_streamed + length(events),
      last_check: System.system_time(:millisecond)
    }
  end

  defp stream_dd_event(event) do
    # Send to Broadway pipeline for correlation
    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:dd_events",
      {:dd_stream_event, event}
    )

    # Send to session-specific topic
    if Map.get(event, :session_id) do
      Phoenix.PubSub.broadcast!(
        PrismaticWeb.PubSub,
        "live_intelligence:session:#{event.session_id}",
        {:dd_stream_event, event}
      )
    end
  end

  # DD pipeline trigger functions
  defp trigger_company_dd_pipeline(identifier, session_id) do
    Task.Supervisor.start_child(
      PrismaticLiveIntelligence.TaskSupervisor,
      fn ->
        # Simulate company DD processing
        simulate_company_dd_processing(identifier, session_id)
      end
    )
  end

  defp trigger_person_dd_pipeline(identifier, session_id) do
    Task.Supervisor.start_child(
      PrismaticLiveIntelligence.TaskSupervisor,
      fn ->
        simulate_person_dd_processing(identifier, session_id)
      end
    )
  end

  defp trigger_generic_dd_pipeline(entity, session_id) do
    Task.Supervisor.start_child(
      PrismaticLiveIntelligence.TaskSupervisor,
      fn ->
        simulate_generic_dd_processing(entity, session_id)
      end
    )
  end

  # Simulation functions
  defp simulate_company_dd_processing(identifier, session_id) do # REAL:DEMO_OK - demo/simulation data generator
    :timer.sleep(:rand.uniform(3000) + 2000)  # 2-5 seconds

    entity_id = "entity_#{:rand.uniform(1000000)}"

    metadata = %{
      source: "commercial_register",
      entity_name: identifier,
      registration_number: "#{:rand.uniform(99999999)}",
      created_via: "dd_stream",
      session_id: session_id
    }

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "dd:entity:#{entity_id}",
      {:dd_entity_created, entity_id, metadata}
    )
  end

  defp simulate_person_dd_processing(identifier, session_id) do # REAL:DEMO_OK - demo/simulation data generator
    :timer.sleep(:rand.uniform(2000) + 1000)  # 1-3 seconds

    entity_id = "person_#{:rand.uniform(1000000)}"

    metadata = %{
      source: "identity_register",
      person_name: identifier,
      birth_year: 1970 + :rand.uniform(40),
      created_via: "dd_stream",
      session_id: session_id
    }

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "dd:entity:#{entity_id}",
      {:dd_entity_created, entity_id, metadata}
    )
  end

  defp simulate_generic_dd_processing(entity, session_id) do # REAL:DEMO_OK - demo/simulation data generator
    :timer.sleep(:rand.uniform(1500) + 500)  # 0.5-2 seconds

    entity_id = "generic_#{:rand.uniform(1000000)}"

    metadata = %{
      source: "generic_dd",
      entity_type: entity.type,
      identifier: entity.identifier,
      created_via: "dd_stream",
      session_id: session_id
    }

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "dd:entity:#{entity_id}",
      {:dd_entity_created, entity_id, metadata}
    )
  end

  # Event generation functions
  defp maybe_generate_entity_change(state) do
    if :rand.uniform() < 0.2 do  # 20% chance
      %{
        type: :entity_registration_change,
        entity: state.entity,
        change_type: Enum.random([:updated, :status_change, :address_change]),
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :dd
      }
    end
  end

  defp maybe_generate_ownership_change(state) do
    if state.entity.type == :company and :rand.uniform() < 0.1 do  # 10% for companies
      %{
        type: :ownership_structure_change,
        entity: state.entity,
        change_details: %{
          new_shareholder: "New Owner #{:rand.uniform(100)}",
          ownership_percentage: :rand.uniform(100)
        },
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :dd
      }
    end
  end

  defp maybe_generate_compliance_update(state) do
    if :rand.uniform() < 0.15 do  # 15% chance
      %{
        type: :compliance_status_update,
        entity: state.entity,
        compliance_type: Enum.random([:tax, :regulatory, :environmental]),
        status: Enum.random([:compliant, :non_compliant, :under_review]),
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :dd
      }
    end
  end

  defp maybe_generate_financial_filing(state) do
    if state.entity.type == :company and :rand.uniform() < 0.1 do  # 10% for companies
      %{
        type: :financial_filing,
        entity: state.entity,
        filing_type: Enum.random([:annual_report, :quarterly_report, :tax_filing]),
        filing_date: System.system_time(:millisecond),
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :dd
      }
    end
  end

  defp maybe_generate_sanctions_check(state) do
    if :rand.uniform() < 0.05 do  # 5% chance
      %{
        type: :sanctions_screening_completed,
        entity: state.entity,
        result: Enum.random([:clear, :potential_match, :confirmed_match]),
        screening_date: System.system_time(:millisecond),
        timestamp: System.system_time(:millisecond),
        session_id: state.session_id,
        stream_type: :dd
      }
    end
  end

  defp assess_change_significance(changes) when is_map(changes) do
    significant_fields = [:ownership, :legal_status, :sanctions_status, :compliance_status]

    has_significant_change = Enum.any?(significant_fields, fn field ->
      Map.has_key?(changes, field)
    end)

    if has_significant_change, do: :high, else: :medium
  end

  defp assess_change_significance(_changes), do: :low

  defp find_sanctions_matches(tracked_entities, updates) do
    # Simplified sanctions matching - in reality would use fuzzy matching
    Enum.filter(tracked_entities, fn entity ->
      Enum.any?(updates, fn update ->
        String.contains?(String.downcase(update.name || ""), String.downcase(entity))
      end)
    end)
  end
end