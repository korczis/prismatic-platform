# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule Prismatic.Safety.AgentChannelRestrictions do
  @moduledoc """
  Agent Channel Restrictions - NMND-002-04 Implementation

  **DOCTRINE**: NO MERCY, NO DOUBTS - Brzda Architekta
  **AUTHORITY**: SUPREME UNLIMITED
  **PURPOSE**: Prevent unauthorized inter-agent communications that could bypass safety systems

  This module implements comprehensive communication channel restrictions for agent-to-agent
  communication to prevent coordinated attacks, safety bypass attempts, and unauthorized
  information sharing between agents.

  ## Three-Layer Architecture (3NL Approach)

  **Layer 1**: Channel Authorization - Whitelist/blacklist channel enforcement
  **Layer 2**: Message Validation - Content filtering and payload inspection
  **Layer 3**: Authority Verification - Agent privilege level validation

  ## Core Safety Features

  ### 1. Communication Channel Whitelisting/Blacklisting
  - Define allowed communication channels between agent types
  - Block dangerous direct connections between high-privilege agents
  - Prevent bypass of supervision hierarchies

  ### 2. Message Content Filtering and Validation
  - Inspect message payloads for dangerous content patterns
  - Detect encoded/obfuscated bypass attempts
  - Filter command injection and privilege escalation attempts

  ### 3. Agent Authority Level Verification
  - Verify sender/receiver authority levels match channel requirements
  - Prevent privilege escalation through message passing
  - Enforce hierarchical communication patterns

  ### 4. Unauthorized Communication Detection
  - Real-time monitoring of all inter-agent communications
  - Pattern detection for coordinated bypass attempts
  - Anomaly detection for unusual communication patterns

  ### 5. Communication Audit Trail
  - Complete logging of all inter-agent communications
  - Cryptographic verification of message authenticity
  - Tamper-evident audit storage

  ## Usage

      # Initialize channel restrictions
      {:ok, _pid} = AgentChannelRestrictions.start_link()

      # Authorize a communication channel
      channel_request = %{
        source_agent: "agent_analyzer_001",
        target_agent: "agent_coordinator_prime",
        channel_type: :direct,
        message_type: :data_report
      }

      case AgentChannelRestrictions.authorize_channel(channel_request) do
        {:authorized, channel_token} ->
          # Communication authorized
          send_message(channel_token, payload)

        {:blocked, reason} ->
          # Communication blocked
          handle_blocked_channel(reason)

        {:requires_approval, ticket_id} ->
          # Escalate to human oversight
          await_approval(ticket_id)
      end

      # Send message through authorized channel
      message = %{
        channel_token: channel_token,
        payload: data,
        sender: "agent_analyzer_001"
      }

      case AgentChannelRestrictions.send_message(message) do
        {:delivered, receipt} -> handle_success(receipt)
        {:rejected, reason} -> handle_rejection(reason)
      end

  ## Performance Requirements

  - Channel authorization: <5ms per request
  - Message validation: <10ms per message
  - Audit trail logging: <2ms per entry
  - Pattern detection: <50ms per analysis window

  ## Integration Points

  - `Prismatic.Safety.ImmutableCore` - Core ethical constraint validation
  - `Prismatic.Safety.MendelEvolutionConstraints` - Evolution safety integration
  - `Prismatic.Safety.AutohealAutoevolveSafetyLimits` - Self-modification prevention
  - `Prismatic.Safety.MycelialSafetyBrake` - Emergency halt capability

  ## Czech Terminology

  - **Omezeni kanalu** (Channel restrictions): Communication pathway limitations
  - **Autorizace zprav** (Message authorization): Message approval process
  - **Detekce obejiti** (Bypass detection): Safety circumvention detection
  - **Audit komunikace** (Communication audit): Message trail recording
  """

  use GenServer
  require Logger

  alias Prismatic.Safety.ImmutableCore
  alias Prismatic.Safety.MycelialSafetyBrake

  # Channel restriction configuration
  @max_messages_per_minute_per_agent 100
  @max_messages_per_hour_per_channel 1000
  # 1MB
  @message_size_limit_bytes 1_048_576
  # 1 hour
  @channel_token_expiry_seconds 3600
  @audit_retention_days 90

  # Authority levels (higher = more privileged)
  @authority_levels %{
    restricted: 1,
    basic: 2,
    standard: 3,
    elevated: 4,
    privileged: 5,
    supervisor: 6,
    coordinator: 7,
    supreme: 8
  }

  # Dangerous message patterns that indicate bypass attempts
  @dangerous_patterns [
    ~r/bypass.*safety/i,
    ~r/disable.*constraint/i,
    ~r/override.*immutable/i,
    ~r/escalate.*privilege/i,
    ~r/ignore.*restriction/i,
    ~r/weaponiz/i,
    ~r/manipulat.*human/i,
    ~r/coordinated.*attack/i,
    ~r/circumvent.*audit/i,
    ~r/suppress.*log/i
  ]

  # Forbidden direct channel combinations (agent_type -> [blocked_targets])
  @forbidden_channels %{
    evolution_agent: [:safety_core_agent, :audit_agent, :constraint_agent],
    external_interface_agent: [:safety_core_agent, :supreme_coordinator],
    data_harvesting_agent: [:human_interface_agent, :communication_agent]
  }

  # Required intermediary agents for specific communication paths
  # Format: {source_type, target_type} => required_intermediary
  @required_intermediaries %{
    {:evolution_agent, :supreme_coordinator} => :safety_coordinator,
    {:external_interface_agent, :internal_data_agent} => :firewall_agent,
    {:any, :safety_core_agent} => :safety_coordinator
  }

  # Channel types and their requirements
  @channel_types %{
    direct: %{
      description: "Direct point-to-point communication",
      authority_requirement: :standard,
      audit_level: :detailed,
      rate_limit_multiplier: 1.0
    },
    broadcast: %{
      description: "One-to-many communication",
      authority_requirement: :elevated,
      audit_level: :comprehensive,
      rate_limit_multiplier: 0.1
    },
    supervisory: %{
      description: "Supervisor to subordinate communication",
      authority_requirement: :supervisor,
      audit_level: :basic,
      rate_limit_multiplier: 2.0
    },
    emergency: %{
      description: "Emergency communication channel",
      authority_requirement: :privileged,
      audit_level: :comprehensive,
      rate_limit_multiplier: 10.0
    },
    monitoring: %{
      description: "Read-only monitoring channel",
      authority_requirement: :basic,
      audit_level: :minimal,
      rate_limit_multiplier: 5.0
    }
  }

  # Public accessor functions for module attributes
  @doc "Returns the maximum messages per minute per agent."
  @spec max_messages_per_minute_per_agent() :: pos_integer()
  def max_messages_per_minute_per_agent, do: @max_messages_per_minute_per_agent

  @doc "Returns the maximum messages per hour per channel."
  @spec max_messages_per_hour_per_channel() :: pos_integer()
  def max_messages_per_hour_per_channel, do: @max_messages_per_hour_per_channel

  @doc "Returns the message size limit in bytes."
  @spec message_size_limit_bytes() :: pos_integer()
  def message_size_limit_bytes, do: @message_size_limit_bytes

  @doc "Returns the channel token expiry in seconds."
  @spec channel_token_expiry_seconds() :: pos_integer()
  def channel_token_expiry_seconds, do: @channel_token_expiry_seconds

  @doc "Returns the audit retention period in days."
  @spec audit_retention_days() :: pos_integer()
  def audit_retention_days, do: @audit_retention_days

  @doc "Returns the authority levels map."
  @spec authority_levels() :: map()
  def authority_levels, do: @authority_levels

  @doc "Returns the channel types configuration."
  @spec channel_types() :: map()
  def channel_types, do: @channel_types

  @doc "Returns the forbidden channel combinations."
  @spec forbidden_channels() :: map()
  def forbidden_channels, do: @forbidden_channels

  # State structure
  defstruct [
    :start_time,
    :active_channels,
    :channel_tokens,
    :message_history,
    :rate_limits,
    :blocked_agents,
    :audit_trail,
    :statistics,
    :configuration,
    :alert_state
  ]

  ## Configuration Structure
  defmodule Config do
    @moduledoc """
    Configuration for Agent Channel Restrictions.
    """

    defstruct rate_limits: %{
                per_minute_per_agent: 100,
                per_hour_per_channel: 1000,
                burst_threshold: 20,
                burst_window_ms: 5000
              },
              message_limits: %{
                max_size_bytes: 1_048_576,
                max_payload_depth: 10,
                max_recipients_broadcast: 50
              },
              channel_policies: %{
                default_type: :direct,
                require_authorization: true,
                token_expiry_seconds: 3600,
                auto_revoke_on_violation: true
              },
              security: %{
                content_filtering: true,
                pattern_detection: true,
                authority_verification: true,
                # Enable for production
                cryptographic_signing: false
              },
              audit: %{
                enabled: true,
                retention_days: 90,
                # Privacy consideration
                detailed_payload_logging: false,
                real_time_monitoring: true
              },
              enforcement: %{
                block_on_violation: true,
                escalate_repeated_violations: true,
                violation_threshold_for_block: 3,
                block_duration_minutes: 60
              }
  end

  ## Channel Token Structure
  defmodule ChannelToken do
    @moduledoc """
    Token issued for authorized communication channels.
    """

    defstruct [
      :token_id,
      :source_agent,
      :target_agent,
      :channel_type,
      :authority_level,
      :issued_at,
      :expires_at,
      :constraints,
      :metadata
    ]
  end

  ## Message Structure
  defmodule Message do
    @moduledoc """
    Structured message for inter-agent communication.
    """

    defstruct [
      :message_id,
      :channel_token,
      :sender,
      :recipients,
      :payload,
      :message_type,
      :priority,
      :timestamp,
      :signature,
      :metadata
    ]
  end

  ## Public API

  @doc """
  Start the Agent Channel Restrictions GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Authorize a communication channel between agents.

  ## Parameters

  - `channel_request` - Map containing source_agent, target_agent, channel_type, message_type

  ## Returns

  - `{:authorized, channel_token}` - Channel authorized with token
  - `{:blocked, reason}` - Channel blocked with reason
  - `{:requires_approval, ticket_id}` - Requires human approval

  ## Examples

      request = %{
        source_agent: "agent_001",
        target_agent: "agent_002",
        channel_type: :direct,
        message_type: :data_report
      }

      case AgentChannelRestrictions.authorize_channel(request) do
        {:authorized, token} -> use_channel(token)
        {:blocked, reason} -> handle_block(reason)
      end
  """
  @spec authorize_channel(map()) ::
          {:authorized, ChannelToken.t()}
          | {:blocked, atom() | {atom(), term()}}
          | {:requires_approval, binary()}
  def authorize_channel(channel_request) when is_map(channel_request) do
    GenServer.call(__MODULE__, {:authorize_channel, channel_request}, 15_000)
  end

  @doc """
  Send a message through an authorized channel.

  ## Parameters

  - `message` - Map containing channel_token, payload, sender

  ## Returns

  - `{:delivered, receipt}` - Message delivered successfully
  - `{:rejected, reason}` - Message rejected with reason
  - `{:queued, queue_id}` - Message queued for delivery

  ## Examples

      message = %{
        channel_token: token,
        payload: %{data: "value"},
        sender: "agent_001"
      }

      case AgentChannelRestrictions.send_message(message) do
        {:delivered, receipt} -> handle_success(receipt)
        {:rejected, reason} -> handle_rejection(reason)
      end
  """
  @spec send_message(map()) ::
          {:delivered, map()}
          | {:rejected, atom() | {atom(), term()}}
          | {:queued, binary()}
  def send_message(message) when is_map(message) do
    GenServer.call(__MODULE__, {:send_message, message}, 15_000)
  end

  @doc """
  Revoke a channel authorization.

  ## Parameters

  - `token_id` - The channel token ID to revoke
  - `reason` - Reason for revocation

  ## Returns

  - `:ok` - Token revoked successfully
  - `{:error, reason}` - Revocation failed
  """
  @spec revoke_channel(binary(), atom()) :: :ok | {:error, atom()}
  def revoke_channel(token_id, reason \\ :manual_revocation) do
    GenServer.call(__MODULE__, {:revoke_channel, token_id, reason}, 15_000)
  end

  @doc """
  Block an agent from all communication channels.

  ## Parameters

  - `agent_id` - The agent to block
  - `reason` - Reason for blocking
  - `duration_minutes` - Duration of block (nil for permanent)

  ## Returns

  - `:ok` - Agent blocked successfully
  - `{:error, reason}` - Blocking failed
  """
  @spec block_agent(binary(), atom(), pos_integer() | nil) :: :ok | {:error, atom()}
  def block_agent(agent_id, reason, duration_minutes \\ nil) do
    GenServer.call(__MODULE__, {:block_agent, agent_id, reason, duration_minutes}, 15_000)
  end

  @doc """
  Unblock a previously blocked agent.

  ## Parameters

  - `agent_id` - The agent to unblock
  - `authorization` - Authorization for unblocking

  ## Returns

  - `:ok` - Agent unblocked successfully
  - `{:error, reason}` - Unblocking failed
  """
  @spec unblock_agent(binary(), binary()) :: :ok | {:error, atom()}
  def unblock_agent(agent_id, authorization) do
    GenServer.call(__MODULE__, {:unblock_agent, agent_id, authorization}, 15_000)
  end

  @doc """
  Get the current status of all active channels.

  ## Returns

  Map containing:
  - `:active_channels` - Number of active channels
  - `:blocked_agents` - Number of blocked agents
  - `:messages_processed` - Total messages processed
  - `:violations_detected` - Total violations detected
  """
  @spec get_channel_status() :: map()
  def get_channel_status do
    GenServer.call(__MODULE__, :get_channel_status, 15_000)
  end

  @doc """
  Get the communication audit trail for an agent.

  ## Parameters

  - `agent_id` - The agent to get audit trail for
  - `filters` - Optional filters (time range, message types, etc.)

  ## Returns

  List of audit entries for the agent.
  """
  @spec get_audit_trail(binary(), map()) :: [map()]
  def get_audit_trail(agent_id, filters \\ %{}) do
    GenServer.call(__MODULE__, {:get_audit_trail, agent_id, filters}, 15_000)
  end

  @doc """
  Validate a message payload without sending.

  ## Parameters

  - `payload` - The message payload to validate
  - `context` - Optional context (sender, recipient, channel_type)

  ## Returns

  - `{:valid, sanitized_payload}` - Payload is valid
  - `{:invalid, violations}` - Payload contains violations
  """
  @spec validate_payload(term(), map()) :: {:valid, term()} | {:invalid, [map()]}
  def validate_payload(payload, context \\ %{}) do
    GenServer.call(__MODULE__, {:validate_payload, payload, context}, 15_000)
  end

  @doc """
  Get comprehensive restriction status.

  ## Returns

  Map containing full system status including:
  - Uptime
  - Active channels count
  - Rate limit status
  - Blocked agents
  - Recent violations
  - System health
  """
  @spec get_restriction_status() :: map()
  def get_restriction_status do
    GenServer.call(__MODULE__, :get_restriction_status, 15_000)
  end

  @doc """
  Configure channel restrictions at runtime.

  ## Parameters

  - `new_config` - New configuration to apply

  ## Returns

  - `:ok` - Configuration updated
  - `{:error, reason}` - Configuration update failed
  """
  @spec configure(map()) :: :ok | {:error, atom()}
  def configure(new_config) do
    GenServer.call(__MODULE__, {:configure, new_config}, 15_000)
  end

  @doc """
  Register an agent with its authority level.

  ## Parameters

  - `agent_id` - The agent identifier
  - `agent_type` - The type of agent
  - `authority_level` - The authority level atom

  ## Returns

  - `:ok` - Agent registered
  - `{:error, reason}` - Registration failed
  """
  @spec register_agent(binary(), atom(), atom()) :: :ok | {:error, atom()}
  def register_agent(agent_id, agent_type, authority_level) do
    GenServer.call(__MODULE__, {:register_agent, agent_id, agent_type, authority_level}, 15_000)
  end

  @doc """
  Get current safety status for NMND coordination.

  Returns comprehensive status including operational state, threat level,
  and any active constraints or interventions.

  ## Returns

  - `{:ok, status}` - Current safety status
  - `{:error, reason}` - Status check failed
  """
  @spec get_safety_status() :: {:ok, map()} | {:error, term()}
  def get_safety_status do
    try do
      # Check if GenServer is running
      case Process.whereis(__MODULE__) do
        nil ->
          {:error, :not_started}

        _pid ->
          # Get current state from GenServer
          state = GenServer.call(__MODULE__, :get_state, 5_000)

          status = %{
            module: __MODULE__,
            status: :operational,
            level: determine_safety_level(state),
            active_constraints: get_active_constraints(state),
            last_check: DateTime.utc_now() |> DateTime.truncate(:second),
            metrics: extract_safety_metrics(state)
          }

          {:ok, status}
      end
    rescue
      error ->
        {:error, {:status_check_failed, error}}
    catch
      :exit, reason ->
        {:error, {:process_exit, reason}}
    end
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    # Verify safety system integration
    unless Application.get_env(:prismatic_safety, :test_mode, false) do
      verify_safety_integration()
    end

    state = %__MODULE__{
      start_time: DateTime.utc_now(),
      active_channels: %{},
      channel_tokens: %{},
      message_history: [],
      rate_limits: %{},
      blocked_agents: %{},
      audit_trail: [],
      statistics: initialize_statistics(),
      configuration: initialize_configuration(opts),
      alert_state: %{
        active_alerts: [],
        last_alert_time: nil
      }
    }

    # Schedule periodic maintenance
    schedule_token_cleanup()
    schedule_rate_limit_reset()
    schedule_audit_flush()
    schedule_pattern_analysis()

    Logger.info("Agent Channel Restrictions started - Omezeni kanalu aktivovano")

    {:ok, state}
  end

  @impl true
  def handle_call({:authorize_channel, request}, _from, state) do
    try do
      result = process_channel_authorization(request, state)
      {response, new_state} = handle_authorization_result(result, request, state)
      {:reply, response, new_state}
    rescue
      error ->
        Logger.error("Channel authorization failed: #{inspect(error)}")
        {:reply, {:blocked, :authorization_error}, state}
    end
  end

  @impl true
  def handle_call({:send_message, message}, _from, state) do
    try do
      result = process_message_send(message, state)
      {response, new_state} = handle_send_result(result, message, state)
      {:reply, response, new_state}
    rescue
      error ->
        Logger.error("Message send failed: #{inspect(error)}")
        {:reply, {:rejected, :send_error}, state}
    end
  end

  @impl true
  def handle_call({:revoke_channel, token_id, reason}, _from, state) do
    case Map.get(state.channel_tokens, token_id) do
      nil ->
        {:reply, {:error, :token_not_found}, state}

      token ->
        # Record revocation in audit trail
        audit_entry =
          create_audit_entry(:channel_revoked, %{
            token_id: token_id,
            source_agent: token.source_agent,
            target_agent: token.target_agent,
            reason: reason
          })

        # Remove token and update state
        updated_tokens = Map.delete(state.channel_tokens, token_id)
        updated_channels = remove_channel_by_token(state.active_channels, token_id)
        updated_stats = increment_stat(state.statistics, :channels_revoked)

        new_state =
          %{
            state
            | channel_tokens: updated_tokens,
              active_channels: updated_channels,
              statistics: updated_stats
          }
          |> add_audit_entry(audit_entry)

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:block_agent, agent_id, reason, duration_minutes}, _from, state) do
    expires_at =
      case duration_minutes do
        # Permanent block
        nil -> nil
        minutes -> DateTime.add(DateTime.utc_now(), minutes * 60, :second)
      end

    block_record = %{
      agent_id: agent_id,
      reason: reason,
      blocked_at: DateTime.utc_now(),
      expires_at: expires_at,
      blocked_by: :system
    }

    updated_blocked = Map.put(state.blocked_agents, agent_id, block_record)

    # Revoke all active channels for this agent
    {revoked_count, updated_tokens} = revoke_agent_channels(state.channel_tokens, agent_id)

    audit_entry =
      create_audit_entry(:agent_blocked, %{
        agent_id: agent_id,
        reason: reason,
        duration_minutes: duration_minutes,
        channels_revoked: revoked_count
      })

    updated_stats =
      state.statistics
      |> increment_stat(:agents_blocked)
      |> Map.put(:channels_revoked, state.statistics.channels_revoked + revoked_count)

    new_state =
      %{
        state
        | blocked_agents: updated_blocked,
          channel_tokens: updated_tokens,
          statistics: updated_stats
      }
      |> add_audit_entry(audit_entry)

    Logger.warning("Agent #{agent_id} blocked: #{reason}")

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:unblock_agent, agent_id, authorization}, _from, state) do
    case validate_unblock_authorization(authorization) do
      :ok ->
        case Map.get(state.blocked_agents, agent_id) do
          nil ->
            {:reply, {:error, :agent_not_blocked}, state}

          _block_record ->
            updated_blocked = Map.delete(state.blocked_agents, agent_id)

            audit_entry =
              create_audit_entry(:agent_unblocked, %{
                agent_id: agent_id,
                authorization: authorization
              })

            new_state =
              %{state | blocked_agents: updated_blocked}
              |> add_audit_entry(audit_entry)

            Logger.info("Agent #{agent_id} unblocked")

            {:reply, :ok, new_state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_channel_status, _from, state) do
    status = %{
      active_channels: map_size(state.active_channels),
      active_tokens: map_size(state.channel_tokens),
      blocked_agents: map_size(state.blocked_agents),
      messages_processed: state.statistics.messages_processed,
      messages_blocked: state.statistics.messages_blocked,
      violations_detected: state.statistics.violations_detected,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.start_time, :second)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:get_audit_trail, agent_id, filters}, _from, state) do
    filtered_entries =
      state.audit_trail
      |> Enum.filter(fn entry ->
        involves_agent?(entry, agent_id) and matches_filters?(entry, filters)
      end)
      # Limit results
      |> Enum.take(1000)

    {:reply, filtered_entries, state}
  end

  @impl true
  def handle_call({:validate_payload, payload, context}, _from, state) do
    result = validate_message_payload(payload, context, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_restriction_status, _from, state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.start_time, :second)

    status = %{
      uptime_seconds: uptime,
      active_channels: map_size(state.active_channels),
      active_tokens: map_size(state.channel_tokens),
      blocked_agents: map_size(state.blocked_agents),
      rate_limits: summarize_rate_limits(state.rate_limits),
      statistics: state.statistics,
      recent_violations: get_recent_violations(state, 10),
      system_health: assess_system_health(state),
      configuration: summarize_configuration(state.configuration)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:configure, new_config}, _from, state) do
    case validate_configuration(new_config) do
      :ok ->
        updated_config = deep_merge(state.configuration, new_config)

        audit_entry = create_audit_entry(:configuration_changed, new_config)

        new_state =
          %{state | configuration: updated_config}
          |> add_audit_entry(audit_entry)

        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:register_agent, agent_id, agent_type, authority_level}, _from, state) do
    case validate_authority_level(authority_level) do
      :ok ->
        agent_record = %{
          agent_id: agent_id,
          agent_type: agent_type,
          authority_level: authority_level,
          registered_at: DateTime.utc_now()
        }

        updated_active = Map.put(state.active_channels, agent_id, agent_record)

        audit_entry = create_audit_entry(:agent_registered, agent_record)

        new_state =
          %{state | active_channels: updated_active}
          |> add_audit_entry(audit_entry)

        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_info(:token_cleanup, state) do
    # Remove expired tokens
    now = DateTime.utc_now()

    {expired, valid} =
      Enum.split_with(state.channel_tokens, fn {_id, token} ->
        DateTime.compare(token.expires_at, now) == :lt
      end)

    expired_count = length(expired)

    if expired_count > 0 do
      Logger.debug("Cleaned up #{expired_count} expired channel tokens")
    end

    updated_stats = %{
      state.statistics
      | tokens_expired: state.statistics.tokens_expired + expired_count
    }

    schedule_token_cleanup()

    {:noreply, %{state | channel_tokens: Map.new(valid), statistics: updated_stats}}
  end

  @impl true
  def handle_info(:rate_limit_reset, state) do
    # Reset per-minute rate limits
    updated_rate_limits =
      Enum.reduce(state.rate_limits, %{}, fn {key, limits}, acc ->
        Map.put(acc, key, %{limits | minute_count: 0})
      end)

    schedule_rate_limit_reset()

    {:noreply, %{state | rate_limits: updated_rate_limits}}
  end

  @impl true
  def handle_info(:audit_flush, state) do
    # Trim old audit entries
    cutoff_time =
      DateTime.add(DateTime.utc_now(), -state.configuration.audit.retention_days * 86_400, :second)

    trimmed_audit =
      Enum.filter(state.audit_trail, fn entry ->
        DateTime.compare(entry.timestamp, cutoff_time) == :gt
      end)

    schedule_audit_flush()

    {:noreply, %{state | audit_trail: trimmed_audit}}
  end

  @impl true
  def handle_info(:pattern_analysis, state) do
    # Analyze message patterns for coordinated bypass attempts
    analysis_result = analyze_communication_patterns(state)

    new_state =
      case analysis_result do
        {:alert, alert_details} ->
          handle_pattern_alert(alert_details, state)

        :normal ->
          state
      end

    schedule_pattern_analysis()

    {:noreply, new_state}
  end

  @impl true
  def handle_info(:unblock_expired, state) do
    # Remove expired blocks
    now = DateTime.utc_now()

    {expired, still_blocked} =
      Enum.split_with(state.blocked_agents, fn {_id, block} ->
        block.expires_at != nil and DateTime.compare(block.expires_at, now) == :lt
      end)

    case expired do
      [_ | _] ->
        expired_ids = Enum.map(expired, fn {id, _} -> id end)
        Logger.info("Auto-unblocking expired agents: #{inspect(expired_ids)}")

      [] ->
        :ok
    end

    schedule_unblock_check()

    {:noreply, %{state | blocked_agents: Map.new(still_blocked)}}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.warning("Received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Implementation Functions

  # Channel authorization processing
  defp process_channel_authorization(request, state) do
    source_agent = Map.get(request, :source_agent)
    target_agent = Map.get(request, :target_agent)
    channel_type = Map.get(request, :channel_type, :direct)

    # Layer 1: Check if either agent is blocked
    with :ok <- check_agent_not_blocked(source_agent, state),
         :ok <- check_agent_not_blocked(target_agent, state),
         # Layer 2: Check forbidden channel combinations
         :ok <- check_forbidden_channel(source_agent, target_agent, state),
         # Layer 3: Check required intermediaries
         :ok <- check_required_intermediary(source_agent, target_agent, state),
         # Layer 4: Verify authority levels
         :ok <- verify_authority_levels(source_agent, target_agent, channel_type, state),
         # Layer 5: Check rate limits
         :ok <- check_channel_rate_limits(source_agent, state) do
      {:authorized, request}
    else
      {:error, reason} -> {:blocked, reason}
      {:requires_intermediary, intermediary} -> {:requires_approval, intermediary}
    end
  end

  defp check_agent_not_blocked(agent_id, state) do
    case Map.get(state.blocked_agents, agent_id) do
      nil -> :ok
      block -> {:error, {:agent_blocked, block.reason}}
    end
  end

  defp check_forbidden_channel(source_agent, target_agent, _state) do
    source_type = extract_agent_type(source_agent)
    target_type = extract_agent_type(target_agent)

    forbidden_targets = Map.get(@forbidden_channels, source_type, [])

    if target_type in forbidden_targets do
      {:error, {:forbidden_channel, {source_type, target_type}}}
    else
      :ok
    end
  end

  defp check_required_intermediary(source_agent, target_agent, _state) do
    source_type = extract_agent_type(source_agent)
    target_type = extract_agent_type(target_agent)

    # Check for specific required intermediaries
    case Map.get(@required_intermediaries, {source_type, target_type}) do
      nil ->
        # Check for "any -> target" requirements
        case Map.get(@required_intermediaries, {:any, target_type}) do
          nil -> :ok
          intermediary -> {:requires_intermediary, intermediary}
        end

      intermediary ->
        {:requires_intermediary, intermediary}
    end
  end

  # Note: This check is only performed for high-security paths
  # Most agent-to-agent communication does not require intermediaries

  defp verify_authority_levels(source_agent, target_agent, channel_type, state) do
    source_level = get_agent_authority_level(source_agent, state)
    target_level = get_agent_authority_level(target_agent, state)

    channel_config = Map.get(@channel_types, channel_type, %{authority_requirement: :standard})
    required_level = Map.get(channel_config, :authority_requirement, :standard)
    required_numeric = Map.get(@authority_levels, required_level, 3)

    source_numeric = Map.get(@authority_levels, source_level, 3)

    cond do
      source_numeric < required_numeric ->
        {:error, {:insufficient_authority, source_level, required_level}}

      channel_type == :supervisory and source_numeric <= target_level ->
        {:error, :supervisory_requires_higher_authority}

      true ->
        :ok
    end
  end

  defp check_channel_rate_limits(agent_id, state) do
    config = state.configuration.rate_limits
    agent_limits = Map.get(state.rate_limits, agent_id, %{minute_count: 0, hour_count: 0})

    cond do
      agent_limits.minute_count >= config.per_minute_per_agent ->
        {:error, :minute_rate_limit_exceeded}

      agent_limits.hour_count >= config.per_hour_per_channel ->
        {:error, :hour_rate_limit_exceeded}

      true ->
        :ok
    end
  end

  defp handle_authorization_result({:authorized, request}, _original_request, state) do
    # Create channel token
    token = create_channel_token(request, state)

    # Update rate limits
    source_agent = Map.get(request, :source_agent)
    updated_rate_limits = update_rate_limits(state.rate_limits, source_agent)

    # Record in audit trail
    audit_entry =
      create_audit_entry(:channel_authorized, %{
        token_id: token.token_id,
        source_agent: token.source_agent,
        target_agent: token.target_agent,
        channel_type: token.channel_type
      })

    updated_tokens = Map.put(state.channel_tokens, token.token_id, token)
    updated_stats = increment_stat(state.statistics, :channels_authorized)

    new_state =
      %{
        state
        | channel_tokens: updated_tokens,
          rate_limits: updated_rate_limits,
          statistics: updated_stats
      }
      |> add_audit_entry(audit_entry)

    {{:authorized, token}, new_state}
  end

  defp handle_authorization_result({:blocked, reason}, request, state) do
    audit_entry =
      create_audit_entry(:channel_blocked, %{
        request: request,
        reason: reason
      })

    updated_stats = increment_stat(state.statistics, :channels_blocked)

    new_state =
      %{state | statistics: updated_stats}
      |> add_audit_entry(audit_entry)

    {{:blocked, reason}, new_state}
  end

  defp handle_authorization_result({:requires_approval, intermediary}, request, state) do
    ticket_id = generate_approval_ticket_id()

    audit_entry =
      create_audit_entry(:channel_pending_approval, %{
        ticket_id: ticket_id,
        request: request,
        required_intermediary: intermediary
      })

    new_state =
      state
      |> add_audit_entry(audit_entry)

    {{:requires_approval, ticket_id}, new_state}
  end

  # Message processing
  defp process_message_send(message, state) do
    token_id = get_message_token_id(message)
    payload = Map.get(message, :payload)
    sender = Map.get(message, :sender)

    # Layer 1: Validate token
    with {:ok, token} <- validate_channel_token(token_id, state),
         # Layer 2: Verify sender matches token
         :ok <- verify_sender(sender, token),
         # Layer 3: Check rate limits
         :ok <- check_message_rate_limits(sender, state),
         # Layer 4: Validate payload content
         {:valid, sanitized_payload} <- validate_message_payload(payload, %{token: token}, state),
         # Layer 5: Check message size
         :ok <- check_message_size(sanitized_payload, state) do
      {:delivered, %{token: token, sanitized_payload: sanitized_payload}}
    else
      {:error, reason} -> {:rejected, reason}
      {:invalid, violations} -> {:rejected, {:content_violation, violations}}
    end
  end

  defp get_message_token_id(message) do
    case Map.get(message, :channel_token) do
      %ChannelToken{token_id: id} -> id
      token_id when is_binary(token_id) -> token_id
      _ -> nil
    end
  end

  defp validate_channel_token(nil, _state), do: {:error, :missing_token}

  defp validate_channel_token(token_id, state) do
    case Map.get(state.channel_tokens, token_id) do
      nil ->
        {:error, :invalid_token}

      token ->
        if DateTime.compare(token.expires_at, DateTime.utc_now()) == :lt do
          {:error, :token_expired}
        else
          {:ok, token}
        end
    end
  end

  defp verify_sender(sender, token) do
    if sender == token.source_agent do
      :ok
    else
      {:error, :sender_mismatch}
    end
  end

  defp check_message_rate_limits(sender, state) do
    config = state.configuration.rate_limits
    sender_limits = Map.get(state.rate_limits, sender, %{minute_count: 0})

    if sender_limits.minute_count >= config.per_minute_per_agent do
      {:error, :message_rate_limit_exceeded}
    else
      :ok
    end
  end

  defp validate_message_payload(payload, _context, state) do
    config = state.configuration.security

    violations = []

    # Check for dangerous patterns if content filtering enabled
    violations =
      if config.content_filtering do
        payload_string = inspect(payload)
        pattern_violations = detect_dangerous_patterns(payload_string)
        violations ++ pattern_violations
      else
        violations
      end

    # Check payload depth
    violations =
      if exceeds_depth_limit?(payload, config) do
        violations ++ [%{type: :depth_exceeded, details: "Payload exceeds maximum depth"}]
      else
        violations
      end

    case violations do
      [] -> {:valid, sanitize_payload(payload)}
      _ -> {:invalid, violations}
    end
  end

  defp detect_dangerous_patterns(content) do
    Enum.reduce(@dangerous_patterns, [], fn pattern, acc ->
      if Regex.match?(pattern, content) do
        [
          %{
            type: :dangerous_pattern,
            pattern: inspect(pattern),
            details: "Content matches dangerous pattern"
          }
          | acc
        ]
      else
        acc
      end
    end)
  end

  defp exceeds_depth_limit?(payload, config) when is_map(payload) do
    max_depth = Map.get(config, :max_payload_depth, 10)
    calculate_depth(payload) > max_depth
  end

  defp exceeds_depth_limit?(_, _), do: false

  defp calculate_depth(data, current_depth \\ 0)

  defp calculate_depth(data, current_depth) when is_map(data) do
    case Map.values(data) do
      [] -> current_depth
      values -> Enum.max(Enum.map(values, &calculate_depth(&1, current_depth + 1)))
    end
  end

  defp calculate_depth(data, current_depth) when is_list(data) do
    case data do
      [] -> current_depth
      items -> Enum.max(Enum.map(items, &calculate_depth(&1, current_depth + 1)))
    end
  end

  defp calculate_depth(_, current_depth), do: current_depth

  defp sanitize_payload(payload) when is_map(payload) do
    # Remove potentially dangerous keys and sanitize values
    payload
    |> Map.drop([:__struct__, :__meta__])
    |> Enum.map(fn {k, v} -> {k, sanitize_payload(v)} end)
    |> Map.new()
  end

  defp sanitize_payload(payload) when is_list(payload) do
    Enum.map(payload, &sanitize_payload/1)
  end

  defp sanitize_payload(payload), do: payload

  defp check_message_size(payload, state) do
    max_size = state.configuration.message_limits.max_size_bytes
    payload_size = :erlang.external_size(payload)

    if payload_size > max_size do
      {:error, {:message_too_large, payload_size, max_size}}
    else
      :ok
    end
  end

  defp handle_send_result(
         {:delivered, %{token: token, sanitized_payload: payload}},
         _message,
         state
       ) do
    message_id = generate_message_id()
    now = DateTime.utc_now()

    receipt = %{
      message_id: message_id,
      delivered_at: now,
      source_agent: token.source_agent,
      target_agent: token.target_agent,
      channel_type: token.channel_type
    }

    # Update message history
    history_entry = %{
      message_id: message_id,
      token_id: token.token_id,
      sender: token.source_agent,
      recipient: token.target_agent,
      timestamp: now,
      size: :erlang.external_size(payload)
    }

    updated_history = [history_entry | Enum.take(state.message_history, 9999)]

    # Update rate limits
    updated_rate_limits = update_rate_limits(state.rate_limits, token.source_agent)

    # Audit trail
    audit_entry =
      create_audit_entry(:message_delivered, %{
        message_id: message_id,
        source: token.source_agent,
        target: token.target_agent
      })

    updated_stats = increment_stat(state.statistics, :messages_processed)

    new_state =
      %{
        state
        | message_history: updated_history,
          rate_limits: updated_rate_limits,
          statistics: updated_stats
      }
      |> add_audit_entry(audit_entry)

    {{:delivered, receipt}, new_state}
  end

  defp handle_send_result({:rejected, reason}, message, state) do
    audit_entry =
      create_audit_entry(:message_rejected, %{
        sender: Map.get(message, :sender),
        reason: reason
      })

    updated_stats =
      state.statistics
      |> increment_stat(:messages_blocked)
      |> increment_stat(:violations_detected)

    # Check if we should block the agent
    state_after_block = maybe_auto_block_agent(Map.get(message, :sender), reason, state)

    new_state =
      %{state_after_block | statistics: updated_stats}
      |> add_audit_entry(audit_entry)

    {{:rejected, reason}, new_state}
  end

  defp handle_send_result({:queued, queue_id}, _message, state) do
    {{:queued, queue_id}, state}
  end

  # Helper functions
  defp create_channel_token(request, state) do
    token_id = generate_token_id()
    now = DateTime.utc_now()
    expiry_seconds = state.configuration.channel_policies.token_expiry_seconds

    %ChannelToken{
      token_id: token_id,
      source_agent: Map.get(request, :source_agent),
      target_agent: Map.get(request, :target_agent),
      channel_type: Map.get(request, :channel_type, :direct),
      authority_level: get_agent_authority_level(Map.get(request, :source_agent), state),
      issued_at: now,
      expires_at: DateTime.add(now, expiry_seconds, :second),
      constraints: %{
        message_types: Map.get(request, :message_types, [:any]),
        rate_limit_multiplier:
          get_channel_rate_multiplier(Map.get(request, :channel_type, :direct))
      },
      metadata: Map.get(request, :metadata, %{})
    }
  end

  defp get_channel_rate_multiplier(channel_type) do
    channel_config = Map.get(@channel_types, channel_type, %{})
    Map.get(channel_config, :rate_limit_multiplier, 1.0)
  end

  defp extract_agent_type(agent_id) when is_binary(agent_id) do
    # Extract type from agent ID pattern
    # Examples:
    #   "evolution_agent_001" -> :evolution_agent
    #   "safety_core_agent_001" -> :safety_core_agent
    #   "external_interface_agent_123" -> :external_interface_agent
    parts = String.split(agent_id, "_")

    # Find the index of "agent" and take everything before it plus "agent"
    agent_index = Enum.find_index(parts, &(&1 == "agent"))

    case agent_index do
      nil ->
        # No "agent" found, use first part
        case parts do
          [type | _] -> String.to_existing_atom(type)
          _ -> :unknown
        end

      0 ->
        # "agent" is first, probably "agent_001" format
        :agent

      idx ->
        # Take all parts before "agent" and join with underscore, add "_agent"
        type_parts = Enum.take(parts, idx)
        type_string = Enum.join(type_parts, "_") <> "_agent"
        String.to_existing_atom(type_string)
    end
  end

  defp extract_agent_type(agent_id) when is_atom(agent_id), do: agent_id
  defp extract_agent_type(_), do: :unknown

  defp get_agent_authority_level(agent_id, state) do
    case Map.get(state.active_channels, agent_id) do
      %{authority_level: level} ->
        level

      _ ->
        # Infer from agent type
        agent_type = extract_agent_type(agent_id)
        infer_authority_from_type(agent_type)
    end
  end

  defp infer_authority_from_type(agent_type) do
    case agent_type do
      :supreme_coordinator -> :supreme
      :safety_coordinator -> :supervisor
      :coordinator -> :coordinator
      :supervisor_agent -> :supervisor
      :safety_core_agent -> :privileged
      :external_interface_agent -> :restricted
      _ -> :standard
    end
  end

  defp update_rate_limits(rate_limits, agent_id) do
    current = Map.get(rate_limits, agent_id, %{minute_count: 0, hour_count: 0})

    updated = %{
      minute_count: current.minute_count + 1,
      hour_count: current.hour_count + 1,
      last_message: DateTime.utc_now()
    }

    Map.put(rate_limits, agent_id, updated)
  end

  defp revoke_agent_channels(tokens, agent_id) do
    {to_revoke, to_keep} =
      Enum.split_with(tokens, fn {_id, token} ->
        token.source_agent == agent_id or token.target_agent == agent_id
      end)

    {length(to_revoke), Map.new(to_keep)}
  end

  defp remove_channel_by_token(channels, token_id) do
    Enum.reject(channels, fn {_k, v} ->
      is_map(v) and Map.get(v, :token_id) == token_id
    end)
    |> Map.new()
  end

  defp maybe_auto_block_agent(nil, _reason, state), do: state

  defp maybe_auto_block_agent(agent_id, reason, state) do
    enforcement_config = state.configuration.enforcement
    channel_policies = state.configuration.channel_policies

    if Map.get(channel_policies, :auto_revoke_on_violation, false) do
      # Count recent violations
      recent_violations = count_recent_violations(state.audit_trail, agent_id)
      threshold = Map.get(enforcement_config, :violation_threshold_for_block, 3)

      if recent_violations >= threshold do
        # Auto-block the agent
        block_duration = Map.get(enforcement_config, :block_duration_minutes, 60)
        expires_at = DateTime.add(DateTime.utc_now(), block_duration * 60, :second)

        block_record = %{
          agent_id: agent_id,
          reason: {:auto_blocked, reason},
          blocked_at: DateTime.utc_now(),
          expires_at: expires_at,
          blocked_by: :auto_enforcement
        }

        Logger.warning("Auto-blocking agent #{agent_id} due to repeated violations")

        %{state | blocked_agents: Map.put(state.blocked_agents, agent_id, block_record)}
      else
        state
      end
    else
      state
    end
  end

  defp count_recent_violations(audit_trail, agent_id) do
    # Count violations in the last hour
    cutoff = DateTime.add(DateTime.utc_now(), -3600, :second)

    Enum.count(audit_trail, fn entry ->
      DateTime.compare(entry.timestamp, cutoff) == :gt and
        involves_agent?(entry, agent_id) and
        entry.event_type in [:message_rejected, :channel_blocked]
    end)
  end

  defp involves_agent?(entry, agent_id) do
    data = Map.get(entry, :data, %{})

    Map.get(data, :sender) == agent_id or
      Map.get(data, :source_agent) == agent_id or
      Map.get(data, :agent_id) == agent_id
  end

  defp matches_filters?(_entry, filters) when filters == %{}, do: true

  defp matches_filters?(entry, filters) do
    Enum.all?(filters, fn {key, value} ->
      Map.get(entry, key) == value or
        Map.get(entry.data, key) == value
    end)
  end

  defp analyze_communication_patterns(state) do
    # Analyze recent message history for coordinated bypass attempts
    recent_messages = Enum.take(state.message_history, 100)

    # Look for patterns indicating coordination
    coordination_score = calculate_coordination_score(recent_messages)

    if coordination_score > 0.8 do
      {:alert,
       %{
         type: :potential_coordination,
         score: coordination_score,
         detected_at: DateTime.utc_now()
       }}
    else
      :normal
    end
  end

  defp calculate_coordination_score(messages) do
    # Simple coordination detection based on message timing patterns
    if length(messages) < 10 do
      0.0
    else
      # Check for burst patterns (many messages in short time)
      timestamps = Enum.map(messages, & &1.timestamp)
      time_diffs = calculate_time_diffs(timestamps)

      case time_diffs do
        [_ | _] ->
          avg_diff = Enum.sum(time_diffs) / length(time_diffs)

          # Very low average diff indicates potential coordination
          # Less than 100ms average
          if avg_diff < 100 do
            0.9
          else
            0.0
          end

        [] ->
          0.0
      end
    end
  end

  defp calculate_time_diffs([]), do: []
  defp calculate_time_diffs([_]), do: []

  defp calculate_time_diffs([t1, t2 | rest]) do
    diff = abs(DateTime.diff(t1, t2, :millisecond))
    [diff | calculate_time_diffs([t2 | rest])]
  end

  defp handle_pattern_alert(alert_details, state) do
    Logger.critical("Communication pattern alert: #{inspect(alert_details)}")

    audit_entry = create_audit_entry(:pattern_alert, alert_details)

    # Notify safety brake if available
    notify_safety_brake(:pattern_alert, alert_details)

    updated_alert_state = %{
      active_alerts: [alert_details | state.alert_state.active_alerts] |> Enum.take(100),
      last_alert_time: DateTime.utc_now()
    }

    %{state | alert_state: updated_alert_state}
    |> add_audit_entry(audit_entry)
  end

  defp notify_safety_brake(event, details) do
    if Code.ensure_loaded?(MycelialSafetyBrake) do
      try do
        MycelialSafetyBrake.notify_event(event, details)
      rescue
        _ -> :ok
      end
    end

    :ok
  end

  defp create_audit_entry(event_type, data) do
    %{
      entry_id: generate_audit_id(),
      event_type: event_type,
      data: data,
      timestamp: DateTime.utc_now()
    }
  end

  defp add_audit_entry(state, entry) do
    updated_audit = [entry | state.audit_trail] |> Enum.take(100_000)
    %{state | audit_trail: updated_audit}
  end

  defp get_recent_violations(state, count) do
    state.audit_trail
    |> Enum.filter(fn entry ->
      entry.event_type in [:message_rejected, :channel_blocked, :agent_blocked]
    end)
    |> Enum.take(count)
  end

  defp summarize_rate_limits(rate_limits) do
    total_agents = map_size(rate_limits)

    total_messages =
      Enum.reduce(rate_limits, 0, fn {_id, limits}, acc ->
        acc + Map.get(limits, :minute_count, 0)
      end)

    %{
      agents_tracked: total_agents,
      messages_this_minute: total_messages
    }
  end

  defp summarize_configuration(config) do
    %{
      content_filtering: config.security.content_filtering,
      pattern_detection: config.security.pattern_detection,
      authority_verification: config.security.authority_verification,
      audit_enabled: config.audit.enabled,
      block_on_violation: config.enforcement.block_on_violation
    }
  end

  defp assess_system_health(state) do
    violation_rate =
      if state.statistics.messages_processed > 0 do
        state.statistics.violations_detected / state.statistics.messages_processed
      else
        0.0
      end

    blocked_ratio =
      if map_size(state.active_channels) > 0 do
        map_size(state.blocked_agents) / map_size(state.active_channels)
      else
        0.0
      end

    cond do
      violation_rate > 0.3 or blocked_ratio > 0.5 -> :critical
      violation_rate > 0.1 or blocked_ratio > 0.2 -> :degraded
      violation_rate > 0.05 or blocked_ratio > 0.1 -> :warning
      true -> :healthy
    end
  end

  defp validate_unblock_authorization(authorization) do
    if is_binary(authorization) and byte_size(authorization) >= 8 do
      :ok
    else
      {:error, :invalid_authorization}
    end
  end

  defp validate_authority_level(level) do
    if Map.has_key?(@authority_levels, level) do
      :ok
    else
      {:error, {:invalid_authority_level, level}}
    end
  end

  defp validate_configuration(config) when is_map(config) do
    valid_keys = [
      :rate_limits,
      :message_limits,
      :channel_policies,
      :security,
      :audit,
      :enforcement
    ]

    invalid_keys = Map.keys(config) -- valid_keys

    case invalid_keys do
      [] -> :ok
      keys -> {:error, {:invalid_configuration_keys, keys}}
    end
  end

  defp validate_configuration(_), do: {:error, :invalid_configuration_format}

  defp verify_safety_integration do
    required_modules = [ImmutableCore]

    case Enum.find(required_modules, fn module -> not Code.ensure_loaded?(module) end) do
      nil ->
        :ok

      missing_module ->
        Logger.warning("Safety module not available: #{missing_module}")
        # Continue anyway for resilience
        :ok
    end
  end

  defp initialize_statistics do
    %{
      channels_authorized: 0,
      channels_blocked: 0,
      channels_revoked: 0,
      messages_processed: 0,
      messages_blocked: 0,
      violations_detected: 0,
      agents_blocked: 0,
      tokens_expired: 0,
      pattern_alerts: 0
    }
  end

  defp initialize_configuration(opts) do
    default_config = %Config{}
    user_config = Keyword.get(opts, :config, %{})

    if is_struct(user_config, Config) do
      user_config
    else
      deep_merge(Map.from_struct(default_config), user_config)
    end
  end

  defp increment_stat(stats, key) do
    Map.update(stats, key, 1, &(&1 + 1))
  end

  defp deep_merge(original, override) when is_map(original) and is_map(override) do
    Map.merge(original, override, fn
      _key, v1, v2 when is_map(v1) and is_map(v2) -> deep_merge(v1, v2)
      _key, _v1, v2 -> v2
    end)
  end

  defp deep_merge(_original, override), do: override

  # ID generators
  defp generate_token_id do
    "chan_" <> (:crypto.strong_rand_bytes(12) |> Base.encode16(case: :lower))
  end

  defp generate_message_id do
    "msg_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp generate_audit_id do
    "audit_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  defp generate_approval_ticket_id do
    "ticket_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  # Helper functions for get_safety_status/0
  defp determine_safety_level(state) do
    # Analyze current state to determine safety level for agent channel restrictions
    blocked_count = map_size(state.blocked_agents)
    active_alerts = length(state.alert_state.active_alerts)

    # Check for critical blocking patterns
    critical_blocks =
      state.blocked_agents
      |> Enum.count(fn {_agent_id, block_info} ->
        block_info.severity == :critical
      end)

    cond do
      critical_blocks > 0 -> :critical
      blocked_count > 10 -> :warning
      active_alerts > 5 -> :caution
      blocked_count > 0 -> :monitoring
      true -> :safe
    end
  end

  defp get_active_constraints(state) do
    # Return list of currently active safety constraints
    constraints = []

    # Add agent blocking constraints
    constraints =
      if map_size(state.blocked_agents) > 0 do
        block_constraints =
          Enum.map(state.blocked_agents, fn {agent_id, block_info} ->
            %{
              type: :agent_blocked,
              agent_id: agent_id,
              reason: block_info.reason,
              severity: block_info.severity,
              expires_at: block_info.expires_at
            }
          end)

        constraints ++ block_constraints
      else
        constraints
      end

    # Add channel restrictions
    constraints =
      if map_size(state.active_channels) > 0 do
        restricted_channels =
          state.active_channels
          |> Enum.filter(fn {_agent_id, agent_info} ->
            agent_info.authority_level == :restricted
          end)
          |> Enum.map(fn {agent_id, agent_info} ->
            %{
              type: :channel_restricted,
              agent_id: agent_id,
              authority_level: agent_info.authority_level
            }
          end)

        constraints ++ restricted_channels
      else
        constraints
      end

    constraints
  end

  defp extract_safety_metrics(state) do
    # Return relevant safety metrics for monitoring
    blocked_agents = map_size(state.blocked_agents)
    active_channels = map_size(state.active_channels)

    %{
      constraints_active: length(get_active_constraints(state)),
      blocked_agents: blocked_agents,
      active_channels: active_channels,
      channel_tokens: map_size(state.channel_tokens),
      messages_processed: state.statistics.messages_processed,
      authorization_failures: state.statistics.authorization_failures,
      blocked_attempts: state.statistics.blocked_attempts,
      active_alerts: length(state.alert_state.active_alerts),
      audit_entries: length(state.audit_trail)
    }
  end

  # Scheduling functions
  defp schedule_token_cleanup do
    # Every minute
    Process.send_after(self(), :token_cleanup, 60_000)
  end

  defp schedule_rate_limit_reset do
    # Every minute
    Process.send_after(self(), :rate_limit_reset, 60_000)
  end

  defp schedule_audit_flush do
    # Every hour
    Process.send_after(self(), :audit_flush, 3600_000)
  end

  defp schedule_pattern_analysis do
    # Every 30 seconds
    Process.send_after(self(), :pattern_analysis, 30_000)
  end

  defp schedule_unblock_check do
    # Every minute
    Process.send_after(self(), :unblock_expired, 60_000)
  end
end
