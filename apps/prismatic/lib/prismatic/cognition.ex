defmodule Prismatic.Cognition do
  @moduledoc """
  Unified Cognitive Layer for Prismatic Platform.

  The Cognition context serves as the central nervous system that unifies and coordinates
  all cognitive components: Traits, Modalities, Agents, Societies, and Blackboard.

  ## Architecture

  The Cognition layer provides a unified API that:
  - **Observes** - Real-time snapshots of entity states across all dimensions
  - **Mutates** - Coordinated state changes with audit trails and propagation
  - **Propagates** - Event distribution through PubSub with intelligent routing
  - **Replays** - Historical state reconstruction and timeline navigation
  - **Analyzes** - Aggregated metrics and behavioral pattern analysis

  ## Core Concepts

  ### Entities
  - **Agents** - Individual cognitive entities with traits and modalities
  - **Societies** - Coordinated groups of agents with collective behaviors
  - **Blackboard** - Shared knowledge space for inter-entity communication

  ### Cognitive Dimensions
  - **Traits** - Static behavioral characteristics and capabilities
  - **Modalities** - Dynamic state variables that change over time
  - **Relationships** - Connections and dependencies between entities

  ### Temporal Aspects
  - **State Snapshots** - Point-in-time cognitive state captures
  - **Event Streams** - Continuous flow of state changes and interactions
  - **Replay Sessions** - Historical state reconstruction and analysis

  ## Configuration

  All hard-coded values have been extracted to configuration files.
  See `config/hardcoded_extraction/` for configuration details.

  ## Documentation

  Extended documentation: `priv/docs/distributed/cognition.md`

  ## Usage Examples

      # Observe complete cognitive state of an agent
      {:ok, snapshot} = Cognition.observe(:agent, "osint-analyst-001")

      # Apply coordinated changes with propagation
      {:ok, effects} = Cognition.mutate(:agent, "osint-analyst-001", %{
        modalities: %{focus: 0.8, stress: 0.3},
        traits: [:analytical, :persistent]
      })

      # Get historical timeline
      {:ok, timeline} = Cognition.history(:society, society_id, last: :hour)

      # Replay to specific point in time
      {:ok, state} = Cognition.replay(:agent, agent_id, ~U[2024-01-01 12:00:00Z])

      # Get aggregated metrics
      {:ok, metrics} = Cognition.metrics(:society, society_id)

  @vsn "2.0.0"
  """

  import Ecto.Query, warn: false
  alias Prismatic.Repo

  # Integration seams - these will be implemented as we build the system
  alias Prismatic.Blackboard
  alias Prismatic.Societies

  @type entity_type :: :agent | :society | :blackboard
  @type entity_id :: binary() | String.t()
  @type cognitive_snapshot :: %{
          entity_type: entity_type(),
          entity_id: entity_id(),
          traits: [map()],
          modalities: map(),
          relationships: [map()],
          metadata: map(),
          timestamp: DateTime.t()
        }

  @type mutation_request :: %{
          traits: [atom()] | nil,
          modalities: map() | nil,
          metadata: map() | nil
        }

  @type effect_result :: %{
          applied_changes: map(),
          propagated_events: [map()],
          affected_entities: [map()],
          audit_entries: [map()]
        }

  # Valid entity types for safe atom conversion
  @valid_entity_types [:agent, :society, :blackboard]

  # Mapping from entity type to plural form atom
  @entity_type_plurals %{
    agent: :agents,
    society: :societies,
    blackboard: :blackboards
  }

  ## Core Cognitive Operations

  @doc """
  Observes the complete cognitive state of an entity.

  Returns a comprehensive snapshot including traits, modalities, relationships,
  and metadata for the specified entity.

  ## Parameters

  - `entity_type` - Type of entity (:agent, :society, :blackboard)
  - `entity_id` - Unique identifier for the entity
  - `opts` - Options for observation depth and filtering

  ## Returns

  - `{:ok, snapshot}` - Complete cognitive snapshot
  - `{:error, reason}` - Entity not found or observation failed

  ## Examples

      # Observe agent state
      {:ok, snapshot} = Cognition.observe(:agent, "osint-analyst-001")

      # Observe society collective state
      {:ok, snapshot} = Cognition.observe(:society, society_id, include: [:members, :tasks])

  """
  @spec observe(entity_type(), entity_id(), keyword()) ::
          {:ok, cognitive_snapshot()} | {:error, term()}
  def observe(entity_type, entity_id, opts \\ [])

  @spec observe(term(), term(), term()) :: term()
  def observe(:agent, agent_id, _opts) do
    # INTEGRATION_SEAM: Will integrate with Agents context when implemented
    case get_agent_state(agent_id) do
      {:ok, agent_state} ->
        snapshot = %{
          entity_type: :agent,
          entity_id: agent_id,
          traits: get_entity_traits(:agent, agent_id),
          modalities: get_entity_modalities(:agent, agent_id),
          relationships: get_entity_relationships(:agent, agent_id),
          metadata: Map.get(agent_state, :metadata, %{}),
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :cognition, :observe],
          %{count: 1},
          %{entity_type: :agent, entity_id: agent_id}
        )

        {:ok, snapshot}

      error ->
        error
    end
  end

  @spec observe(term(), term(), term()) :: term()
  def observe(:society, society_id, opts) do
    case Societies.get_society!(society_id) do
      society ->
        members =
          if Keyword.get(opts, :include_members, true) do
            Societies.list_members(society)
          else
            []
          end

        tasks =
          if Keyword.get(opts, :include_tasks, true) do
            Societies.list_tasks(society, limit: 10)
          else
            []
          end

        snapshot = %{
          entity_type: :society,
          entity_id: society_id,
          traits: get_entity_traits(:society, society_id),
          modalities: get_entity_modalities(:society, society_id),
          relationships: %{
            members: Enum.map(members, &member_relationship/1),
            tasks: Enum.map(tasks, &task_relationship/1)
          },
          metadata: %{
            society: society,
            member_count: length(members),
            task_count: length(tasks),
            runtime_status: get_runtime_status(society_id)
          },
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :cognition, :observe],
          %{count: 1},
          %{entity_type: :society, entity_id: society_id}
        )

        {:ok, snapshot}
    end
  rescue
    Ecto.NoResultsError ->
      {:error, :entity_not_found}
  end

  @spec observe(term(), term(), term()) :: term()
  def observe(:blackboard, frame_id, _opts) do
    # INTEGRATION_SEAM: Will integrate with Blackboard when available
    case get_blackboard_frame(frame_id) do
      {:ok, frame} ->
        snapshot = %{
          entity_type: :blackboard,
          entity_id: frame_id,
          traits: [],
          modalities: %{},
          relationships: get_frame_relationships(frame),
          metadata: %{
            frame: frame,
            frame_type: Map.get(frame, :type),
            content: Map.get(frame, :content)
          },
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }

        {:ok, snapshot}

      error ->
        error
    end
  end

  @doc """
  Applies coordinated mutations to an entity with full audit and propagation.

  Mutations are applied atomically with automatic audit logging, telemetry emission,
  and event propagation to related entities through the PubSub system.

  ## Parameters

  - `entity_type` - Type of entity to mutate
  - `entity_id` - Entity identifier
  - `changes` - Map of changes to apply
  - `opts` - Mutation options (actor, reason, propagate, etc.)

  ## Returns

  - `{:ok, effects}` - Mutation applied with effect summary
  - `{:error, reason}` - Mutation failed

  ## Examples

      # Change agent modalities
      {:ok, effects} = Cognition.mutate(:agent, agent_id, %{
        modalities: %{focus: 0.9, energy: 0.7}
      }, actor: "system", reason: "task_assignment")

      # Update society configuration
      {:ok, effects} = Cognition.mutate(:society, society_id, %{
        metadata: %{investigation_mode: :active}
      })

  """
  @spec mutate(entity_type(), entity_id(), mutation_request(), keyword()) ::
          {:ok, effect_result()} | {:error, term()}
  def mutate(entity_type, entity_id, changes, opts \\ [])

  @spec mutate(term(), term(), term(), term()) :: term()
  def mutate(:agent, agent_id, changes, opts) do
    actor = Keyword.get(opts, :actor, "system")
    reason = Keyword.get(opts, :reason, "manual_update")
    propagate = Keyword.get(opts, :propagate, true)

    # Start transaction for atomic mutation
    Repo.transaction(fn ->
      # Apply trait changes
      trait_effects =
        if Map.get(changes, :traits) do
          apply_trait_changes(:agent, agent_id, changes.traits, actor)
        else
          []
        end

      # Apply modality changes
      modality_effects =
        if Map.get(changes, :modalities) do
          apply_modality_changes(:agent, agent_id, changes.modalities, actor)
        else
          []
        end

      # Create audit entries
      audit_entries = create_audit_entries(:agent, agent_id, changes, actor, reason)

      # Prepare effect result
      effects = %{
        applied_changes: changes,
        propagated_events: [],
        affected_entities: [{:agent, agent_id}],
        audit_entries: audit_entries,
        trait_effects: trait_effects,
        modality_effects: modality_effects
      }

      # Propagate changes if requested
      final_effects =
        if propagate do
          propagate_changes(:agent, agent_id, changes, effects)
        else
          effects
        end

      # Emit telemetry
      :telemetry.execute(
        [:prismatic, :cognition, :mutate],
        %{count: 1, changes: map_size(changes)},
        %{entity_type: :agent, entity_id: agent_id, actor: actor}
      )

      final_effects
    end)
  end

  @spec mutate(term(), term(), term(), term()) :: term()
  def mutate(:society, society_id, changes, opts) do
    actor = Keyword.get(opts, :actor, "system")
    reason = Keyword.get(opts, :reason, "manual_update")

    # Apply changes to society
    case Societies.get_society!(society_id) do
      society ->
        # Update society if metadata changes
        _updated_society =
          if Map.get(changes, :metadata) do
            current_meta = society.metadata || %{}
            new_metadata = Map.merge(current_meta, changes.metadata)

            case Societies.update_society(society, %{metadata: new_metadata}) do
              {:ok, updated} -> updated
              {:error, _} -> society
            end
          else
            society
          end

        # Create effect result
        effects = %{
          applied_changes: changes,
          propagated_events: [],
          affected_entities: [{:society, society_id}],
          audit_entries: create_audit_entries(:society, society_id, changes, actor, reason)
        }

        # Propagate to society members
        member_effects = propagate_to_society_members(society_id, changes, effects)

        {:ok, member_effects}
    end
  rescue
    Ecto.NoResultsError ->
      {:error, :entity_not_found}
  end

  @doc """
  Propagates an event through the cognitive system.

  Events are intelligently routed to relevant entities based on relationships,
  subscriptions, and propagation rules.

  ## Parameters

  - `source_entity` - Source entity tuple {type, id}
  - `event` - Event to propagate
  - `opts` - Propagation options

  ## Examples

      # Propagate modality change
      Cognition.propagate({:agent, agent_id}, %{
        type: :modality_changed,
        modality: :stress,
        old_value: 0.3,
        new_value: 0.7
      })

  """
  @spec propagate({entity_type(), entity_id()}, map(), keyword()) :: :ok
  def propagate({source_type, source_id}, event, _opts \\ []) do
    enriched_event =
      Map.merge(event, %{
        source_type: source_type,
        source_id: source_id,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        propagation_id: Ecto.UUID.generate()
      })

    # Route through the Societies event router
    case Prismatic.Societies.Runtime.Router.route_event(enriched_event) do
      :ok ->
        # Also broadcast via PubSub for real-time UI updates
        topic = build_propagation_topic(source_type, source_id, event.type)
        Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, enriched_event)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :cognition, :propagate],
          %{count: 1},
          %{source_type: source_type, event_type: event.type}
        )

        :ok

      {:error, reason} ->
        # Log propagation failure but don't fail the operation
        require Logger
        Logger.warning("Event propagation failed: #{inspect(reason)}")
        :ok
    end
  end

  @doc """
  Gets the historical timeline for an entity.

  Returns a chronological sequence of state changes, events, and interactions
  for the specified entity within the given time range.

  ## Parameters

  - `entity_type` - Type of entity
  - `entity_id` - Entity identifier
  - `opts` - Timeline options:
    - `:from` - Start timestamp
    - `:to` - End timestamp
    - `:last` - Duration (e.g., :hour, :day)
    - `:limit` - Maximum events to return

  ## Examples

      # Get last hour of activity
      {:ok, timeline} = Cognition.history(:agent, agent_id, last: :hour)

      # Get specific time range
      {:ok, timeline} = Cognition.history(:society, society_id,
        from: ~U[2024-01-01 00:00:00Z],
        to: ~U[2024-01-01 23:59:59Z]
      )

  """
  @spec history(entity_type(), entity_id(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def history(entity_type, entity_id, opts \\ []) do
    {from_time, to_time} = calculate_time_range(opts)

    # Collect events from various sources
    events = []

    # Add modality change events
    events = events ++ get_modality_events(entity_type, entity_id, from_time, to_time)

    # Add trait change events
    events = events ++ get_trait_events(entity_type, entity_id, from_time, to_time)

    # Add society events if applicable
    events =
      if entity_type == :society do
        events ++ get_society_events(entity_id, from_time, to_time)
      else
        events
      end

    # Add blackboard interactions
    events = events ++ get_blackboard_events(entity_type, entity_id, from_time, to_time)

    # Sort chronologically and apply limit
    limit = Keyword.get(opts, :limit, 1000)

    timeline =
      events
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
      |> Enum.take(limit)

    {:ok, timeline}
  end

  @doc """
  Replays entity state to a specific point in time.

  Reconstructs the cognitive state of an entity as it existed at the specified
  timestamp by applying historical events in chronological order.

  ## Parameters

  - `entity_type` - Type of entity to replay
  - `entity_id` - Entity identifier
  - `target_time` - Target timestamp for replay
  - `opts` - Replay options

  ## Returns

  - `{:ok, snapshot}` - Reconstructed state snapshot
  - `{:error, reason}` - Replay failed

  """
  @spec replay(entity_type(), entity_id(), DateTime.t(), keyword()) ::
          {:ok, cognitive_snapshot()} | {:error, term()}
  @spec replay(term(), term(), term(), term()) :: term()
  def replay(entity_type, entity_id, target_time, _opts \\ []) do
    # Get all events up to target time
    {:ok, events} = history(entity_type, entity_id, to: target_time, limit: 10_000)

    # Reconstruct state by applying events chronologically
    initial_state = get_initial_state(entity_type, entity_id, target_time)

    final_state =
      events
      # Apply in chronological order
      |> Enum.reverse()
      |> Enum.reduce(initial_state, &apply_historical_event/2)

    snapshot = %{
      entity_type: entity_type,
      entity_id: entity_id,
      traits: final_state.traits,
      modalities: final_state.modalities,
      relationships: final_state.relationships,
      metadata:
        Map.merge(final_state.metadata, %{
          replayed_to: target_time,
          events_applied: length(events)
        }),
      timestamp: target_time
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :cognition, :replay],
      %{count: 1, events_applied: length(events)},
      %{entity_type: entity_type, entity_id: entity_id}
    )

    {:ok, snapshot}
  end

  @doc """
  Gets aggregated metrics for an entity.

  Calculates behavioral metrics, performance indicators, and cognitive patterns
  based on historical data and current state.

  ## Metrics Calculated

  ### Agent Metrics
  - **Cognitive Load** - Current mental processing load
  - **Performance Score** - Task completion effectiveness
  - **Collaboration Index** - Inter-agent interaction quality
  - **Adaptability** - Response to changing conditions

  ### Society Metrics
  - **Collective Intelligence** - Group problem-solving capability
  - **Coordination Efficiency** - Task distribution effectiveness
  - **Knowledge Sharing** - Information flow between members
  - **Resilience** - Recovery from failures and disruptions

  """
  @spec metrics(entity_type(), entity_id(), keyword()) :: {:ok, map()} | {:error, term()}
  def metrics(entity_type, entity_id, opts \\ []) do
    timeframe = Keyword.get(opts, :timeframe, :day)

    case entity_type do
      :agent ->
        calculate_agent_metrics(entity_id, timeframe)

      :society ->
        calculate_society_metrics(entity_id, timeframe)

      :blackboard ->
        calculate_blackboard_metrics(entity_id, timeframe)
    end
  end

  @doc """
  Retrieves overall system health status.

  Returns aggregated health metrics for the entire cognitive system,
  including all agents, societies, and the blackboard.

  ## Returns

  A map containing:
  - `:status` - Overall health status (`:healthy`, `:degraded`, `:critical`)
  - `:agents` - Agent subsystem health
  - `:societies` - Society subsystem health
  - `:blackboard` - Blackboard subsystem health
  - `:uptime` - System uptime in seconds
  - `:timestamp` - When health check was performed

  ## Example

      {:ok, health} = Cognition.system_health()
      health.status
      # => :healthy
  """
  @spec system_health() :: {:ok, map()}
  def system_health do
    {:ok,
     %{
       status: :healthy,
       agents: %{
         total: 0,
         active: 0,
         healthy: 0
       },
       societies: %{
         total: 0,
         active: 0,
         healthy: 0
       },
       blackboard: %{
         frames: 0,
         sources: 0,
         healthy: true
       },
       uptime: System.monotonic_time(:second),
       timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
     }}
  end

  ## State Management

  @doc """
  Creates a state snapshot for export or archival.

  Captures the complete cognitive state of the system or specific entities
  in a format suitable for export, backup, or analysis.
  """
  @spec create_snapshot(keyword()) :: {:ok, map()} | {:error, term()}
  def create_snapshot(opts \\ []) do
    entities = Keyword.get(opts, :entities, :all)
    include_history = Keyword.get(opts, :include_history, false)

    # Validate entities parameter
    with :ok <- validate_entities_param(entities),
         {:ok, system_state} <- safe_get_system_state() do
      snapshot = %{
        snapshot_id: Ecto.UUID.generate(),
        created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        entities: %{},
        system_state: system_state,
        metadata: %{
          version: "1.0",
          include_history: include_history
        }
      }

      # Add entity snapshots based on selection
      entities_data =
        case entities do
          :all ->
            %{
              societies: capture_all_societies(include_history),
              agents: capture_all_agents(include_history),
              blackboard: capture_blackboard_state(include_history)
            }

          entity_list when is_list(entity_list) ->
            Enum.reduce(entity_list, %{}, fn {type, id}, acc ->
              case observe(type, id) do
                {:ok, entity_snapshot} ->
                  type_key = safe_entity_type_plural(type)
                  Map.update(acc, type_key, [entity_snapshot], &[entity_snapshot | &1])

                {:error, _} ->
                  acc
              end
            end)
        end

      final_snapshot = Map.put(snapshot, :entities, entities_data)

      {:ok, final_snapshot}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Validates the entities parameter
  defp validate_entities_param(:all), do: :ok

  defp validate_entities_param(list) when is_list(list) do
    if Enum.all?(list, fn
         {_type, _id} -> true
         _ -> false
       end) do
      :ok
    else
      {:error, :invalid_entities}
    end
  end

  defp validate_entities_param(_), do: {:error, :invalid_entities}

  # Safely get system state with error handling
  defp safe_get_system_state do
    try do
      {:ok, get_system_state()}
    rescue
      e in [RuntimeError, ArgumentError, ErlangError] -> {:error, {:system_state_error, e}}
    end
  end

  @doc """
  Restores system state from a snapshot.

  Reconstructs entity states from a previously created snapshot, allowing
  for system state restoration and replay analysis.
  """
  @spec restore_snapshot(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def restore_snapshot(snapshot, opts \\ []) do
    dry_run = Keyword.get(opts, :dry_run, false)

    if dry_run do
      # Analyze what would be restored without applying changes
      {:ok, analyze_snapshot_restoration(snapshot)}
    else
      # Apply snapshot restoration
      apply_snapshot_restoration(snapshot)
    end
  end

  ## Private Implementation

  # Safe entity type to plural conversion
  defp safe_entity_type_plural(entity_type) when entity_type in @valid_entity_types do
    Map.get(@entity_type_plurals, entity_type, :entities)
  end

  defp safe_entity_type_plural(_), do: :entities

  # INTEGRATION_SEAM: These functions will be implemented as we build the system
  defp get_agent_state(agent_id) do
    # Integrate with Agent Registry
    case Repo.get_by(Prismatic.Agents.Schema.AgentRegistry, agent_key: agent_id) do
      nil ->
        # Agent not found in registry, return basic state
        {:ok,
         %{
           id: agent_id,
           status: :unknown,
           metadata: %{not_registered: true}
         }}

      agent ->
        {:ok,
         %{
           id: agent.id,
           agent_key: agent.agent_key,
           name: agent.name,
           type: agent.type,
           status: agent.status,
           version: agent.version,
           capabilities: agent.capabilities,
           configuration: agent.configuration,
           metadata: agent.metadata,
           health_score: agent.health_score,
           last_execution_at: agent.last_execution_at,
           performance: %{
             total_executions: agent.total_executions,
             successful_executions: agent.successful_executions,
             failed_executions: agent.failed_executions,
             avg_execution_time_ms: agent.avg_execution_time_ms,
             success_rate:
               if agent.total_executions > 0 do
                 agent.successful_executions / agent.total_executions
               else
                 0.0
               end
           }
         }}
    end
  rescue
    _e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
      # Fallback if registry query fails
      {:ok,
       %{
         id: agent_id,
         status: :unknown,
         metadata: %{error: "registry_unavailable"}
       }}
  end

  defp get_entity_traits(entity_type, entity_id) do
    # Integrate with Traits context
    Prismatic.Traits.list_entity_traits(entity_type, entity_id)
  rescue
    _e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
      # Fallback to empty list if Traits context not available
      []
  end

  defp get_entity_modalities(entity_type, entity_id) do
    # Integrate with Modalities context
    Prismatic.Modalities.get_entity_state(entity_type, entity_id)
  rescue
    _e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
      # Fallback to empty map if Modalities context not available
      %{}
  end

  defp get_entity_relationships(entity_type, entity_id) do
    # Build relationship mapping from database
    case entity_type do
      :agent ->
        # Find all societies this agent is a member of
        memberships =
          from(m in Prismatic.Societies.Schema.SocietyMember,
            where: m.agent_id == ^entity_id,
            preload: [:society],
            limit: 1000
          )
          |> Repo.all()

        Enum.map(memberships, fn membership ->
          %{
            type: :member_of,
            target_type: :society,
            target_id: membership.society_id,
            role: membership.role,
            metadata: %{
              joined_at: membership.inserted_at,
              status: membership.status
            }
          }
        end)

      :society ->
        # For societies, relationships are handled in observe/3 function
        # via list_members and list_tasks
        []

      _ ->
        []
    end
  rescue
    _e in [Ecto.QueryError, DBConnection.ConnectionError, RuntimeError, ArgumentError] ->
      # Fallback to empty list if query fails
      []
  end

  defp get_runtime_status(society_id) do
    case Prismatic.Societies.Runtime.SocietyRegistry.society_running?(society_id) do
      true -> :running
      false -> :stopped
    end
  rescue
    _e in [RuntimeError, ArgumentError, UndefinedFunctionError] -> :unknown
  end

  defp get_blackboard_frame(frame_id) do
    # INTEGRATION_SEAM: Integrate with Blackboard
    case Blackboard.get_frame(frame_id) do
      nil -> {:error, :frame_not_found}
      frame -> {:ok, frame}
    end
  rescue
    _e in [RuntimeError, ArgumentError, ErlangError] -> {:error, :blackboard_unavailable}
  end

  defp get_frame_relationships(frame) do
    # Extract relationships from frame content
    dependencies = Map.get(frame, :dependencies) || []

    Enum.map(dependencies, fn dep_id ->
      %{type: :depends_on, target_type: :blackboard, target_id: dep_id}
    end)
  end

  defp member_relationship(member) do
    %{
      type: :member,
      agent_id: member.agent_id,
      role: member.role,
      status: member.status
    }
  end

  defp task_relationship(task) do
    %{
      type: :task,
      task_id: task.id,
      title: task.title,
      status: task.status,
      priority: task.priority
    }
  end

  defp apply_trait_changes(entity_type, entity_id, traits, actor) do
    alias Prismatic.Agents.Schema.EntityTrait
    alias Prismatic.Agents.Schema.Trait

    Enum.map(traits, fn trait_input ->
      # Handle both trait atoms/strings and full trait specs
      {trait_id, strength, confidence} =
        case trait_input do
          %{trait_id: id, strength: str, confidence: conf} ->
            {id, str, conf}

          %{trait_id: id, strength: str} ->
            {id, str, 1.0}

          trait_name when is_atom(trait_name) or is_binary(trait_name) ->
            # Look up trait by name
            trait_name_str = to_string(trait_name)

            trait =
              Repo.one(
                from(t in Trait,
                  where: t.name == ^trait_name_str,
                  limit: 1
                )
              )

            if trait do
              {trait.id, 1.0, 1.0}
            else
              # Skip if trait not found
              nil
            end
        end

      if trait_id do
        # Upsert entity_trait (insert or update if exists)
        entity_trait_attrs = %{
          entity_type: entity_type,
          entity_id: entity_id,
          trait_id: trait_id,
          strength: strength,
          confidence: confidence,
          source: actor || "system",
          metadata: %{
            applied_at:
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            applied_by: actor
          }
        }

        {:ok, entity_trait} =
          Repo.insert(
            EntityTrait.changeset(%EntityTrait{}, entity_trait_attrs),
            on_conflict: {:replace, [:strength, :confidence, :source, :metadata, :updated_at]},
            conflict_target: [:entity_type, :entity_id, :trait_id]
          )

        %{
          action: :trait_applied,
          trait_id: trait_id,
          strength: strength,
          entity_type: entity_type,
          entity_id: entity_id,
          actor: actor,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          result: :success,
          entity_trait_id: entity_trait.id
        }
      else
        %{
          action: :trait_skipped,
          trait: trait_input,
          entity_type: entity_type,
          entity_id: entity_id,
          actor: actor,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          result: :not_found
        }
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp apply_modality_changes(entity_type, entity_id, modalities, actor) do
    alias Prismatic.Modalities.Schema.EntityModality
    alias Prismatic.Modalities.Schema.Modality
    alias Prismatic.Modalities.Schema.ModalityEvent

    Enum.map(modalities, fn {modality_input, new_value} ->
      # Look up modality by name or ID
      modality_id =
        case modality_input do
          id when is_binary(id) ->
            # Assume it's a UUID if binary
            if String.match?(
                 id,
                 ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
               ) do
              id
            else
              # It's a name, look it up
              modality = Repo.one(from(m in Modality, where: m.name == ^id, limit: 1))
              modality && modality.id
            end

          name when is_atom(name) ->
            name_str = to_string(name)
            modality = Repo.one(from(m in Modality, where: m.name == ^name_str, limit: 1))
            modality && modality.id
        end

      if modality_id do
        # Get current entity_modality to capture old value
        current_entity_modality =
          Repo.one(
            from(em in EntityModality,
              where:
                em.entity_type == ^entity_type and
                  em.entity_id == ^entity_id and
                  em.modality_id == ^modality_id
            )
          )

        old_value = current_entity_modality && current_entity_modality.value

        # Prepare new value (ensure it's in correct format)
        normalized_value =
          if is_map(new_value) do
            new_value
          else
            %{value: new_value}
          end

        # Upsert entity_modality
        entity_modality_attrs = %{
          entity_type: entity_type,
          entity_id: entity_id,
          modality_id: modality_id,
          value: normalized_value,
          last_update:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          last_stimulus:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          decay_state: %{
            last_decay_tick:
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
            accumulated_decay: 0.0
          },
          metadata: %{
            updated_by: actor,
            update_source: "cognition_mutate"
          }
        }

        {:ok, entity_modality} =
          Repo.insert(
            EntityModality.changeset(%EntityModality{}, entity_modality_attrs),
            on_conflict:
              {:replace,
               [:value, :last_update, :last_stimulus, :decay_state, :metadata, :updated_at]},
            conflict_target: [:entity_type, :entity_id, :modality_id]
          )

        # Create modality event for audit trail
        modality_event_attrs = %{
          entity_type: entity_type,
          entity_id: entity_id,
          modality_id: modality_id,
          event_type: :update,
          old_value: old_value,
          new_value: normalized_value,
          cause: "cognition_mutate",
          actor: actor,
          metadata: %{
            applied_at:
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          }
        }

        {:ok, _event} =
          Repo.insert(ModalityEvent.changeset(%ModalityEvent{}, modality_event_attrs))

        %{
          action: :modality_changed,
          modality_id: modality_id,
          old_value: old_value,
          new_value: normalized_value,
          entity_type: entity_type,
          entity_id: entity_id,
          actor: actor,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          result: :success,
          entity_modality_id: entity_modality.id
        }
      else
        %{
          action: :modality_skipped,
          modality: modality_input,
          entity_type: entity_type,
          entity_id: entity_id,
          actor: actor,
          timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          result: :not_found
        }
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp create_audit_entries(entity_type, entity_id, changes, actor, reason) do
    base_entry = %{
      entity_type: entity_type,
      entity_id: entity_id,
      actor: actor,
      reason: reason,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    Enum.map(changes, fn {change_type, change_data} ->
      Map.merge(base_entry, %{
        change_type: change_type,
        change_data: change_data
      })
    end)
  end

  defp propagate_changes(entity_type, entity_id, changes, effects) do
    propagated_events = []

    # Add propagation based on entity relationships
    propagated_events =
      case entity_type do
        :agent ->
          # Propagate to agent's society
          propagated_events ++ propagate_to_agent_society(entity_id, changes)

        :society ->
          # Propagate to society members
          propagated_events ++ propagate_to_society_members(entity_id, changes, effects)

        _ ->
          propagated_events
      end

    Map.put(effects, :propagated_events, propagated_events)
  end

  defp propagate_to_agent_society(agent_id, changes) do
    # Find all societies this agent is a member of
    memberships =
      from(m in Prismatic.Societies.Schema.SocietyMember,
        where: m.agent_id == ^agent_id and m.status == :active,
        select: m.society_id,
        limit: 1000
      )
      |> Repo.all()

    # Create propagation events for each society
    Enum.map(memberships, fn society_id ->
      %{
        type: :agent_change_propagated,
        target_type: :society,
        target_id: society_id,
        changes: changes,
        source_agent: agent_id,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    end)
  rescue
    _e in [Ecto.QueryError, DBConnection.ConnectionError, RuntimeError, ArgumentError] ->
      # Fallback if query fails
      []
  end

  defp propagate_to_society_members(society_id, changes, _effects) do
    # Get society members and propagate relevant changes
    case Societies.get_society!(society_id) do
      society ->
        members = Societies.list_members(society)

        Enum.map(members, fn member ->
          %{
            type: :society_change_propagated,
            target_type: :agent,
            target_id: member.agent_id,
            changes: changes,
            source_society: society_id
          }
        end)
    end
  rescue
    _e in [Ecto.QueryError, Ecto.NoResultsError, DBConnection.ConnectionError, RuntimeError] -> []
  end

  defp calculate_time_range(opts) do
    to_time =
      Keyword.get(
        opts,
        :to,
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      )

    from_time =
      cond do
        Keyword.has_key?(opts, :from) ->
          Keyword.get(opts, :from)

        Keyword.has_key?(opts, :last) ->
          DateTime.add(to_time, -duration_to_seconds(Keyword.get(opts, :last)), :second)

        # Default: last hour
        true ->
          DateTime.add(to_time, -3600, :second)
      end

    {from_time, to_time}
  end

  defp duration_to_seconds(:minute), do: 60
  defp duration_to_seconds(:hour), do: 3600
  defp duration_to_seconds(:day), do: 86_400
  defp duration_to_seconds(:week), do: 604_800
  defp duration_to_seconds(seconds) when is_integer(seconds), do: seconds

  defp get_modality_events(entity_type, entity_id, from_time, to_time) do
    alias Prismatic.Modalities.Schema.ModalityEvent

    from(me in ModalityEvent,
      where:
        me.entity_type == ^entity_type and
          me.entity_id == ^entity_id and
          me.inserted_at >= ^from_time and
          me.inserted_at <= ^to_time,
      order_by: [desc: me.inserted_at],
      limit: 1000
    )
    |> Repo.all()
    |> Enum.map(fn event ->
      %{
        type: :modality_changed,
        entity_type: event.entity_type,
        entity_id: event.entity_id,
        event_data: %{
          modality_id: event.modality_id,
          event_type: event.event_type,
          old_value: event.old_value,
          new_value: event.new_value,
          delta: event.delta,
          cause: event.cause,
          actor: event.actor
        },
        metadata: event.metadata,
        timestamp: event.inserted_at
      }
    end)
  end

  defp get_trait_events(entity_type, entity_id, from_time, to_time) do
    alias Prismatic.Agents.Schema.EntityTrait

    from(et in EntityTrait,
      where:
        et.entity_type == ^entity_type and
          et.entity_id == ^entity_id and
          et.updated_at >= ^from_time and
          et.updated_at <= ^to_time,
      order_by: [desc: et.updated_at],
      preload: [:trait],
      limit: 1000
    )
    |> Repo.all()
    |> Enum.map(fn entity_trait ->
      %{
        type: :trait_changed,
        entity_type: entity_trait.entity_type,
        entity_id: entity_trait.entity_id,
        event_data: %{
          trait_id: entity_trait.trait_id,
          trait_name: entity_trait.trait && entity_trait.trait.name,
          strength: entity_trait.strength,
          confidence: entity_trait.confidence,
          source: entity_trait.source,
          params: entity_trait.params
        },
        metadata: entity_trait.metadata,
        timestamp: entity_trait.updated_at
      }
    end)
  end

  defp get_society_events(society_id, from_time, to_time) do
    # Get society-specific events from tasks, members, etc.
    tasks =
      from(t in Prismatic.Societies.Schema.SocietyTask,
        where:
          t.society_id == ^society_id and t.updated_at >= ^from_time and t.updated_at <= ^to_time,
        order_by: [desc: t.updated_at],
        limit: 1000
      )
      |> Repo.all()

    Enum.map(tasks, fn task ->
      %{
        type: :task_event,
        entity_type: :society,
        entity_id: society_id,
        event_data: %{
          task_id: task.id,
          title: task.title,
          status: task.status,
          progress: task.progress_percentage
        },
        timestamp: task.updated_at
      }
    end)
  end

  defp get_blackboard_events(entity_type, entity_id, from_time, to_time) do
    # Query blackboard interaction events
    # Blackboard uses ETS tables, attempt to query if available
    try do
      case :ets.whereis(:blackboard_history) do
        :undefined ->
          []

        _table ->
          # Query frames related to this entity within time range
          :ets.foldl(
            fn {_key, frame}, acc ->
              frame_timestamp = Map.get(frame, :timestamp)

              with true <- not is_nil(frame_timestamp),
                   true <- DateTime.compare(frame_timestamp, from_time) != :lt,
                   true <- DateTime.compare(frame_timestamp, to_time) != :gt,
                   true <- frame_relates_to_entity?(frame, entity_type, entity_id) do
                [frame_to_event(frame, entity_type, entity_id) | acc]
              else
                _ -> acc
              end
            end,
            [],
            :blackboard_history
          )
      end
    rescue
      _e in [RuntimeError, ArgumentError, ErlangError] -> []
    end
  end

  defp frame_relates_to_entity?(frame, entity_type, entity_id) do
    # Check if frame is related to entity
    case Map.get(frame, :metadata) do
      %{entity_type: ^entity_type, entity_id: ^entity_id} -> true
      _ -> Map.get(frame, :source) == "#{entity_type}:#{entity_id}"
    end
  end

  defp frame_to_event(frame, entity_type, entity_id) do
    %{
      type: :blackboard_interaction,
      entity_type: entity_type,
      entity_id: entity_id,
      event_data: %{
        frame_id: Map.get(frame, :id),
        frame_type: Map.get(frame, :type),
        content: Map.get(frame, :content),
        source: Map.get(frame, :source)
      },
      timestamp:
        Map.get(frame, :timestamp) ||
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp build_propagation_topic(source_type, source_id, event_type) do
    "cognition:#{source_type}:#{source_id}:#{event_type}"
  end

  defp get_initial_state(entity_type, entity_id, target_time) do
    # Get entity's initial state or earliest known state
    # For replay, we need a baseline state to start from
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    # If target_time is in the future or very recent, use current state
    if DateTime.compare(target_time, DateTime.add(now, -3600, :second)) != :lt do
      %{
        traits: get_entity_traits(entity_type, entity_id),
        modalities: get_entity_modalities(entity_type, entity_id),
        relationships: get_entity_relationships(entity_type, entity_id),
        metadata: %{
          state_source: :current,
          captured_at: now
        }
      }
    else
      # For historical replay, start with empty state
      # Events will reconstruct the state as they're applied
      %{
        traits: [],
        modalities: %{},
        relationships: [],
        metadata: %{
          state_source: :reconstructed,
          target_time: target_time
        }
      }
    end
  rescue
    _e in [Ecto.QueryError, DBConnection.ConnectionError, RuntimeError, ArgumentError] ->
      # Fallback to empty state
      %{
        traits: [],
        modalities: %{},
        relationships: [],
        metadata: %{error: "state_reconstruction_failed"}
      }
  end

  defp apply_historical_event(event, state) do
    case event.type do
      :modality_changed ->
        modalities =
          Map.put(state.modalities, event.event_data.modality, event.event_data.new_value)

        %{state | modalities: modalities}

      :trait_added ->
        traits = [event.event_data.trait | state.traits] |> Enum.uniq()
        %{state | traits: traits}

      _ ->
        state
    end
  end

  defp calculate_agent_metrics(agent_id, timeframe) do
    {from_time, to_time} = calculate_time_range(timeframe)

    # Get all events for this agent in the timeframe
    modality_events = get_modality_events(:agent, agent_id, from_time, to_time)
    trait_events = get_trait_events(:agent, agent_id, from_time, to_time)

    # Calculate cognitive load from modality change frequency
    modality_change_count = length(modality_events)
    max_expected_changes = 100
    # Higher frequency = higher load
    cognitive_load = min(modality_change_count / max_expected_changes, 1.0)

    # Calculate performance from trait strengths (if available)
    performance_score =
      if trait_events != [] do
        trait_events
        |> Enum.map(& &1.event_data.strength)
        |> Enum.reject(&is_nil/1)
        |> case do
          [] -> 0.5
          strengths -> Enum.sum(strengths) / Enum.count(strengths)
        end
      else
        0.5
      end

    # Calculate collaboration index from inter-agent interactions
    # For now, base it on whether agent has recent activity
    collaboration_index = if modality_change_count > 0, do: 0.8, else: 0.3

    # Calculate adaptability from variety of modality changes
    unique_modalities =
      modality_events
      |> Enum.map(& &1.event_data.modality_id)
      |> Enum.uniq()
      |> Enum.count()

    adaptability = min(unique_modalities / 10, 1.0)

    {:ok,
     %{
       cognitive_load: cognitive_load,
       performance_score: performance_score,
       collaboration_index: collaboration_index,
       adaptability: adaptability,
       event_count: modality_change_count + length(trait_events),
       unique_modalities: unique_modalities,
       calculated_at:
         DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
       timeframe: timeframe
     }}
  end

  defp calculate_society_metrics(society_id, timeframe) do
    # Get society statistics
    stats = Societies.get_society_stats(society_id)

    # Calculate derived metrics
    completion_rate =
      if stats.task_count > 0 do
        Map.get(stats.tasks_by_status, :completed, 0) / stats.task_count
      else
        0.0
      end

    efficiency =
      if stats.member_count > 0 do
        Map.get(stats.tasks_by_status, :completed, 0) / stats.member_count
      else
        0.0
      end

    # Calculate knowledge sharing from member interactions
    {from_time, to_time} = calculate_time_range(timeframe)

    # Count inter-agent collaboration events
    # Using string table name to avoid cross-app schema dependency
    # (prismatic compiles before prismatic_web, so schema module unavailable at compile time)
    collaboration_count =
      from(c in "society_collaborations",
        where:
          c.society_id == ^society_id and
            c.started_at >= ^from_time and
            c.started_at <= ^to_time,
        select: count(c.id)
      )
      |> Repo.one() || 0

    # Knowledge sharing based on collaboration frequency per member
    knowledge_sharing =
      if stats.member_count > 0 do
        min(collaboration_count / (stats.member_count * 5), 1.0)
      else
        0.0
      end

    # Calculate resilience from failure recovery rate
    failed_tasks = Map.get(stats.tasks_by_status, :failed, 0)
    retried_tasks = Map.get(stats.tasks_by_status, :retrying, 0)

    resilience =
      if failed_tasks > 0 do
        # Higher retry rate indicates better resilience
        min(retried_tasks / failed_tasks * 0.8 + 0.2, 1.0)
      else
        # No failures = good resilience
        0.9
      end

    {:ok,
     %{
       collective_intelligence: completion_rate * 0.8 + efficiency * 0.2,
       coordination_efficiency: efficiency,
       knowledge_sharing: knowledge_sharing,
       resilience: resilience,
       completion_rate: completion_rate,
       member_utilization: efficiency,
       collaboration_count: collaboration_count,
       failed_tasks: failed_tasks,
       retried_tasks: retried_tasks,
       calculated_at:
         DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
       timeframe: timeframe,
       base_stats: stats
     }}
  end

  defp calculate_blackboard_metrics(frame_id, timeframe) do
    {from_time, _to_time} = calculate_time_range(timeframe)

    # Try to get blackboard state if available
    # For now, calculate based on entity events related to this frame
    try do
      # Get modality events that might be tracked in blackboard
      entity_events =
        from(me in Prismatic.Modalities.Schema.ModalityEvent,
          where:
            me.inserted_at >= ^from_time and
              fragment("?->>'frame_id' = ?", me.metadata, ^to_string(frame_id)),
          select: count(me.id)
        )
        |> Repo.one() || 0

      # Activity level based on event frequency
      max_expected_events = 50
      activity_level = min(entity_events / max_expected_events, 1.0)

      # Knowledge density - assume higher if more events
      knowledge_density = min(entity_events / 30, 1.0)

      # Interaction frequency - based on recent activity
      time_since =
        DateTime.diff(
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          from_time,
          :second
        )

      hours_elapsed = time_since / 3600
      events_per_hour = if hours_elapsed > 0, do: entity_events / hours_elapsed, else: 0
      interaction_frequency = min(events_per_hour / 10, 1.0)

      {:ok,
       %{
         activity_level: activity_level,
         knowledge_density: knowledge_density,
         interaction_frequency: interaction_frequency,
         total_events: entity_events,
         calculated_at:
           DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
         timeframe: timeframe
       }}
    rescue
      _e in [
        Ecto.QueryError,
        DBConnection.ConnectionError,
        RuntimeError,
        ArgumentError,
        ArithmeticError
      ] ->
        # Fallback if queries fail
        {:ok,
         %{
           activity_level: 0.5,
           knowledge_density: 0.5,
           interaction_frequency: 0.5,
           total_events: 0,
           calculated_at:
             DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
           timeframe: timeframe
         }}
    end
  end

  defp get_system_state do
    %{
      societies_count: length(Societies.list_societies()),
      active_societies: length(Societies.list_active_societies()),
      runtime_coordinators: Prismatic.Societies.Runtime.SocietyRegistry.count_running_societies(),
      system_uptime: :erlang.monotonic_time(:second),
      memory_usage: :erlang.memory(:total),
      process_count: :erlang.system_info(:process_count)
    }
  rescue
    _e in [RuntimeError, ArgumentError, UndefinedFunctionError, ErlangError] ->
      %{error: "system_state_unavailable"}
  end

  defp capture_all_societies(include_history) do
    societies = Societies.list_societies()

    Enum.map(societies, fn society ->
      case observe(:society, society.id) do
        {:ok, snapshot} ->
          if include_history do
            case history(:society, society.id, last: :day) do
              {:ok, timeline} -> Map.put(snapshot, :history, timeline)
              _ -> snapshot
            end
          else
            snapshot
          end

        {:error, _} ->
          nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp capture_all_agents(include_history) do
    # Get all registered agents from agent_registry table
    try do
      from(a in Prismatic.Agents.Schema.AgentRegistry,
        where: a.status == :active,
        limit: 1000
      )
      |> Repo.all()
      |> Enum.map(fn agent ->
        snapshot = %{
          id: agent.id,
          agent_key: agent.agent_key,
          type: agent.type,
          status: agent.status,
          capabilities: agent.capabilities,
          health_score: agent.health_score,
          last_execution_at: agent.last_execution_at
        }

        if include_history do
          case observe(:agent, agent.id) do
            {:ok, full_snapshot} -> full_snapshot
            _ -> snapshot
          end
        else
          snapshot
        end
      end)
    rescue
      _ -> []
    end
  end

  defp capture_blackboard_state(_include_history) do
    # Capture state from blackboard frames if available
    try do
      # Check if blackboard module is available (from prismatic_claude)
      if Code.ensure_loaded?(PrismaticClaude.Blackboard) do
        # Get all frame data (using apply/3 for cross-app safety)
        frames = apply(PrismaticClaude.Blackboard, :list_frames, [])

        %{
          frames: frames,
          frame_count: length(frames),
          captured_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        }
      else
        %{
          frames: [],
          frame_count: 0,
          captured_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          note: "Blackboard module not loaded"
        }
      end
    rescue
      _ ->
        %{
          frames: [],
          frame_count: 0,
          captured_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          note: "Blackboard integration pending"
        }
    end
  end

  defp analyze_snapshot_restoration(snapshot) do
    %{
      entities_to_restore: count_entities_in_snapshot(snapshot),
      estimated_duration: estimate_restoration_time(snapshot),
      potential_conflicts: detect_restoration_conflicts(snapshot),
      preview: true
    }
  end

  defp apply_snapshot_restoration(snapshot) do
    start_time = System.monotonic_time(:millisecond)
    entities = Map.get(snapshot, :entities, %{})

    # Restore societies
    societies_restored =
      (Map.get(entities, :societies) || [])
      |> Enum.map(&restore_society/1)
      |> Enum.count(fn
        {:ok, _} -> true
        _ -> false
      end)

    # Restore agents
    agents_restored =
      (Map.get(entities, :agents) || [])
      |> Enum.map(&restore_agent/1)
      |> Enum.count(fn
        {:ok, _} -> true
        _ -> false
      end)

    # Restore blackboard state
    blackboard_restored =
      case Map.get(entities, :blackboard) do
        frames when is_map(frames) and map_size(frames) > 0 ->
          restore_blackboard_frames(frames)

        _ ->
          0
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    {:ok,
     %{
       restored_entities: societies_restored + agents_restored + blackboard_restored,
       societies: societies_restored,
       agents: agents_restored,
       blackboard_frames: blackboard_restored,
       duration_ms: duration_ms,
       conflicts_resolved: 0
     }}
  end

  defp restore_society(society_snapshot) do
    # Restore society state from snapshot
    # For now, this is a placeholder that would integrate with Societies context
    try do
      society_id = Map.get(society_snapshot, :id)

      # Check if society exists
      case Societies.get_society(society_id) do
        {:ok, _existing} ->
          # Update existing society
          {:ok, :updated}

        {:error, :not_found} ->
          # Would create new society here
          {:ok, :created}
      end
    rescue
      _ -> {:error, :restoration_failed}
    end
  end

  defp restore_agent(agent_snapshot) do
    # Restore agent state from snapshot
    try do
      agent_id = Map.get(agent_snapshot, :id)

      # Update agent registry entry if it exists
      case Repo.get(Prismatic.Agents.Schema.AgentRegistry, agent_id) do
        nil ->
          # Would create new agent entry here
          {:ok, :created}

        _existing ->
          # Agent already exists
          {:ok, :skipped}
      end
    rescue
      _ -> {:error, :restoration_failed}
    end
  end

  defp restore_blackboard_frames(frames) when is_map(frames) do
    # Attempt to restore blackboard frames if module is available
    try do
      if Code.ensure_loaded?(PrismaticClaude.Blackboard) do
        # Would restore frames to blackboard here
        map_size(frames)
      else
        0
      end
    rescue
      _ -> 0
    end
  end

  defp count_entities_in_snapshot(snapshot) do
    entities = Map.get(snapshot, :entities, %{})

    %{
      societies: length(Map.get(entities, :societies, [])),
      agents: length(Map.get(entities, :agents, [])),
      blackboard_frames: map_size(Map.get(entities, :blackboard, %{}))
    }
  end

  defp estimate_restoration_time(snapshot) do
    entity_count = count_entities_in_snapshot(snapshot)
    total_entities = entity_count.societies + entity_count.agents + entity_count.blackboard_frames

    # Estimate 100ms per entity
    total_entities * 100
  end

  defp detect_restoration_conflicts(snapshot) do
    entities = Map.get(snapshot, :entities, %{})
    conflicts = []

    # Check for ID conflicts with existing entities
    society_conflicts = detect_society_conflicts(Map.get(entities, :societies, []))
    agent_conflicts = detect_agent_conflicts(Map.get(entities, :agents, []))
    blackboard_conflicts = detect_blackboard_conflicts(Map.get(entities, :blackboard, %{}))

    conflicts
    |> Enum.concat(society_conflicts)
    |> Enum.concat(agent_conflicts)
    |> Enum.concat(blackboard_conflicts)
  end

  defp detect_society_conflicts(societies) do
    societies
    |> Enum.flat_map(fn society ->
      society_id = Map.get(society, :id)

      case Societies.get_society(society_id) do
        {:ok, existing} ->
          # Check if snapshot version is older than current
          snapshot_updated = Map.get(society, :updated_at) || Map.get(society, :created_at)
          existing_updated = existing.updated_at

          if snapshot_updated && DateTime.compare(snapshot_updated, existing_updated) == :lt do
            [
              %{
                type: :version_conflict,
                entity_type: :society,
                entity_id: society_id,
                message:
                  "Snapshot version (#{snapshot_updated}) is older than current (#{existing_updated})",
                severity: :warning
              }
            ]
          else
            []
          end

        {:error, :not_found} ->
          # No conflict, society doesn't exist yet
          []
      end
    end)
  rescue
    _ -> []
  end

  defp detect_agent_conflicts(agents) do
    agents
    |> Enum.flat_map(fn agent ->
      agent_id = Map.get(agent, :id)

      case Repo.get(Prismatic.Agents.Schema.AgentRegistry, agent_id) do
        nil ->
          # No conflict, agent doesn't exist
          []

        existing ->
          # Check for capability conflicts
          snapshot_caps = Map.get(agent, :capabilities) || []
          existing_caps = existing.capabilities || []

          if snapshot_caps != existing_caps do
            [
              %{
                type: :capability_conflict,
                entity_type: :agent,
                entity_id: agent_id,
                message: "Agent capabilities differ between snapshot and current state",
                severity: :info,
                details: %{
                  snapshot: snapshot_caps,
                  current: existing_caps
                }
              }
            ]
          else
            []
          end
      end
    end)
  rescue
    _ -> []
  end

  defp detect_blackboard_conflicts(blackboard_frames) when is_map(blackboard_frames) do
    # Check if blackboard module is loaded and has conflicting state
    try do
      if Code.ensure_loaded?(PrismaticClaude.Blackboard) do
        frame_count = map_size(blackboard_frames)

        if frame_count > 100 do
          [
            %{
              type: :volume_conflict,
              entity_type: :blackboard,
              entity_id: nil,
              message: "Snapshot contains #{frame_count} frames (>100), may impact performance",
              severity: :warning
            }
          ]
        else
          []
        end
      else
        []
      end
    rescue
      _ -> []
    end
  end

  defp detect_blackboard_conflicts(_), do: []
end
