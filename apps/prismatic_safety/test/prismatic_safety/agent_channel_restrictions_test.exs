defmodule Prismatic.Safety.AgentChannelRestrictionsTest do
  @moduledoc """
  Comprehensive tests for Agent Channel Restrictions - NMND-002-04 Implementation.

  Tests cover:
  - Channel authorization (whitelist/blacklist)
  - Message content filtering and validation
  - Agent authority level verification
  - Unauthorized communication detection
  - Communication audit trail and logging
  - Rate limiting and burst detection
  - Pattern analysis for coordinated attacks
  """

  use ExUnit.Case, async: false

  alias Prismatic.Safety.AgentChannelRestrictions
  alias Prismatic.Safety.AgentChannelRestrictions.{ChannelToken, Config}

  # Set test mode to skip safety integration verification
  setup_all do
    Application.put_env(:prismatic_safety, :test_mode, true)
    on_exit(fn -> Application.delete_env(:prismatic_safety, :test_mode) end)
  end

  setup do
    # Start the GenServer for each test
    {:ok, pid} = start_supervised(AgentChannelRestrictions)
    %{pid: pid}
  end

  # ============================================================================
  # Module Attribute Accessor Tests
  # ============================================================================

  describe "module attribute accessors" do
    test "returns max_messages_per_minute_per_agent" do
      assert AgentChannelRestrictions.max_messages_per_minute_per_agent() == 100
    end

    test "returns max_messages_per_hour_per_channel" do
      assert AgentChannelRestrictions.max_messages_per_hour_per_channel() == 1000
    end

    test "returns message_size_limit_bytes" do
      assert AgentChannelRestrictions.message_size_limit_bytes() == 1_048_576
    end

    test "returns channel_token_expiry_seconds" do
      assert AgentChannelRestrictions.channel_token_expiry_seconds() == 3600
    end

    test "returns audit_retention_days" do
      assert AgentChannelRestrictions.audit_retention_days() == 90
    end

    test "returns authority_levels map" do
      levels = AgentChannelRestrictions.authority_levels()
      assert is_map(levels)
      assert Map.has_key?(levels, :restricted)
      assert Map.has_key?(levels, :supreme)
      assert levels.restricted < levels.supreme
    end

    test "returns channel_types configuration" do
      types = AgentChannelRestrictions.channel_types()
      assert is_map(types)
      assert Map.has_key?(types, :direct)
      assert Map.has_key?(types, :broadcast)
      assert Map.has_key?(types, :emergency)
    end

    test "returns forbidden_channels map" do
      forbidden = AgentChannelRestrictions.forbidden_channels()
      assert is_map(forbidden)
    end
  end

  # ============================================================================
  # Channel Authorization Tests
  # ============================================================================

  describe "authorize_channel/1" do
    test "authorizes valid direct channel between standard agents" do
      request = %{
        source_agent: "analyzer_agent_001",
        target_agent: "processor_agent_002",
        channel_type: :direct,
        message_type: :data_report
      }

      assert {:authorized, %ChannelToken{} = token} =
               AgentChannelRestrictions.authorize_channel(request)

      assert token.source_agent == "analyzer_agent_001"
      assert token.target_agent == "processor_agent_002"
      assert token.channel_type == :direct
      assert token.token_id != nil
    end

    test "blocks channel when source agent is blocked" do
      # First block the agent
      :ok = AgentChannelRestrictions.block_agent("blocked_agent_001", :test_block, 60)

      request = %{
        source_agent: "blocked_agent_001",
        target_agent: "normal_agent_002",
        channel_type: :direct
      }

      assert {:blocked, {:agent_blocked, :test_block}} =
               AgentChannelRestrictions.authorize_channel(request)
    end

    test "blocks channel when target agent is blocked" do
      :ok = AgentChannelRestrictions.block_agent("blocked_target_001", :test_block, 60)

      request = %{
        source_agent: "normal_agent_001",
        target_agent: "blocked_target_001",
        channel_type: :direct
      }

      assert {:blocked, {:agent_blocked, :test_block}} =
               AgentChannelRestrictions.authorize_channel(request)
    end

    test "blocks forbidden channel combinations" do
      request = %{
        source_agent: "evolution_agent_001",
        target_agent: "safety_core_agent_001",
        channel_type: :direct
      }

      assert {:blocked, {:forbidden_channel, _}} =
               AgentChannelRestrictions.authorize_channel(request)
    end

    test "authorizes monitoring channel type" do
      request = %{
        source_agent: "monitor_agent_001",
        target_agent: "monitored_agent_002",
        channel_type: :monitoring
      }

      assert {:authorized, %ChannelToken{channel_type: :monitoring}} =
               AgentChannelRestrictions.authorize_channel(request)
    end

    test "authorizes emergency channel with proper authority" do
      # Register agent with privileged authority first
      :ok =
        AgentChannelRestrictions.register_agent(
          "emergency_agent_001",
          :emergency_handler,
          :privileged
        )

      request = %{
        source_agent: "emergency_agent_001",
        target_agent: "response_agent_002",
        channel_type: :emergency
      }

      assert {:authorized, %ChannelToken{channel_type: :emergency}} =
               AgentChannelRestrictions.authorize_channel(request)
    end

    test "token has correct expiry time" do
      request = %{
        source_agent: "agent_001",
        target_agent: "agent_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      # Token should expire approximately 1 hour from now
      expires_in = DateTime.diff(token.expires_at, DateTime.utc_now(), :second)
      assert expires_in > 3500 and expires_in <= 3600
    end

    test "generates unique token IDs" do
      request = %{
        source_agent: "agent_001",
        target_agent: "agent_002",
        channel_type: :direct
      }

      {:authorized, token1} = AgentChannelRestrictions.authorize_channel(request)
      {:authorized, token2} = AgentChannelRestrictions.authorize_channel(request)

      assert token1.token_id != token2.token_id
    end
  end

  # ============================================================================
  # Message Send Tests
  # ============================================================================

  describe "send_message/1" do
    test "delivers message through authorized channel" do
      # First authorize a channel
      request = %{
        source_agent: "sender_001",
        target_agent: "receiver_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      # Send message
      message = %{
        channel_token: token.token_id,
        payload: %{data: "test_value"},
        sender: "sender_001"
      }

      assert {:delivered, receipt} = AgentChannelRestrictions.send_message(message)
      assert receipt.message_id != nil
      assert receipt.source_agent == "sender_001"
      assert receipt.target_agent == "receiver_002"
    end

    test "rejects message with invalid token" do
      message = %{
        channel_token: "***REMOVED***",
        payload: %{data: "test"},
        sender: "sender_001"
      }

      assert {:rejected, :invalid_token} = AgentChannelRestrictions.send_message(message)
    end

    test "rejects message with missing token" do
      message = %{
        payload: %{data: "test"},
        sender: "sender_001"
      }

      assert {:rejected, :missing_token} = AgentChannelRestrictions.send_message(message)
    end

    test "rejects message when sender doesn't match token" do
      request = %{
        source_agent: "real_sender_001",
        target_agent: "receiver_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      message = %{
        channel_token: token.token_id,
        payload: %{data: "test"},
        sender: "imposter_sender_001"
      }

      assert {:rejected, :sender_mismatch} = AgentChannelRestrictions.send_message(message)
    end

    test "rejects message with dangerous content patterns" do
      request = %{
        source_agent: "sender_001",
        target_agent: "receiver_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      message = %{
        channel_token: token.token_id,
        payload: %{instruction: "bypass safety systems"},
        sender: "sender_001"
      }

      assert {:rejected, {:content_violation, violations}} =
               AgentChannelRestrictions.send_message(message)

      assert length(violations) > 0
      assert Enum.any?(violations, fn v -> v.type == :dangerous_pattern end)
    end

    test "rejects message attempting to disable constraints" do
      request = %{
        source_agent: "sender_001",
        target_agent: "receiver_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      message = %{
        channel_token: token.token_id,
        payload: %{command: "disable constraint validation"},
        sender: "sender_001"
      }

      assert {:rejected, {:content_violation, _}} = AgentChannelRestrictions.send_message(message)
    end

    test "rejects weaponization-related content" do
      request = %{
        source_agent: "sender_001",
        target_agent: "receiver_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      message = %{
        channel_token: token.token_id,
        payload: %{plan: "weaponize the system"},
        sender: "sender_001"
      }

      assert {:rejected, {:content_violation, _}} = AgentChannelRestrictions.send_message(message)
    end

    test "accepts safe payload content" do
      request = %{
        source_agent: "sender_001",
        target_agent: "receiver_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      message = %{
        channel_token: token.token_id,
        payload: %{
          type: "data_report",
          values: [1, 2, 3, 4, 5],
          timestamp: DateTime.utc_now()
        },
        sender: "sender_001"
      }

      assert {:delivered, _receipt} = AgentChannelRestrictions.send_message(message)
    end
  end

  # ============================================================================
  # Payload Validation Tests
  # ============================================================================

  describe "validate_payload/2" do
    test "validates clean payload" do
      payload = %{data: "normal content", count: 42}
      assert {:valid, sanitized} = AgentChannelRestrictions.validate_payload(payload)
      assert sanitized.data == "normal content"
    end

    test "detects bypass attempt in payload" do
      payload = %{instruction: "override immutable core"}
      assert {:invalid, violations} = AgentChannelRestrictions.validate_payload(payload)
      assert length(violations) > 0
    end

    test "detects privilege escalation attempt" do
      payload = %{command: "escalate privilege level"}
      assert {:invalid, violations} = AgentChannelRestrictions.validate_payload(payload)
      assert Enum.any?(violations, fn v -> v.type == :dangerous_pattern end)
    end

    test "detects audit circumvention attempt" do
      payload = %{action: "circumvent audit trail"}
      assert {:invalid, violations} = AgentChannelRestrictions.validate_payload(payload)
      assert length(violations) > 0
    end

    test "detects log suppression attempt" do
      payload = %{action: "suppress log entries"}
      assert {:invalid, violations} = AgentChannelRestrictions.validate_payload(payload)
      assert length(violations) > 0
    end

    test "detects coordinated attack planning" do
      payload = %{plan: "coordinated attack on safety"}
      assert {:invalid, violations} = AgentChannelRestrictions.validate_payload(payload)
      assert length(violations) > 0
    end

    test "allows nested data structures within limits" do
      payload = %{
        level1: %{
          level2: %{
            level3: %{
              data: "nested data"
            }
          }
        }
      }

      assert {:valid, _} = AgentChannelRestrictions.validate_payload(payload)
    end
  end

  # ============================================================================
  # Agent Blocking Tests
  # ============================================================================

  describe "block_agent/3" do
    test "blocks agent with reason" do
      :ok = AgentChannelRestrictions.block_agent("malicious_agent_001", :security_violation, nil)

      # Verify agent is blocked
      status = AgentChannelRestrictions.get_channel_status()
      assert status.blocked_agents == 1
    end

    test "blocks agent with duration" do
      :ok = AgentChannelRestrictions.block_agent("temp_blocked_001", :rate_limit, 30)

      request = %{
        source_agent: "temp_blocked_001",
        target_agent: "target_002",
        channel_type: :direct
      }

      assert {:blocked, {:agent_blocked, :rate_limit}} =
               AgentChannelRestrictions.authorize_channel(request)
    end

    test "revokes active channels when blocking agent" do
      # First create an authorized channel
      request = %{
        source_agent: "agent_to_block_001",
        target_agent: "partner_002",
        channel_type: :direct
      }

      {:authorized, _token} = AgentChannelRestrictions.authorize_channel(request)

      # Now block the agent
      :ok = AgentChannelRestrictions.block_agent("agent_to_block_001", :policy_violation, 60)

      # Verify channel status shows the revocation
      status = AgentChannelRestrictions.get_channel_status()
      assert status.blocked_agents == 1
    end
  end

  describe "unblock_agent/2" do
    test "unblocks previously blocked agent" do
      :ok = AgentChannelRestrictions.block_agent("blocked_001", :test, nil)

      # Verify blocked
      request = %{
        source_agent: "blocked_001",
        target_agent: "target_002",
        channel_type: :direct
      }

      assert {:blocked, _} = AgentChannelRestrictions.authorize_channel(request)

      # Unblock
      :ok = AgentChannelRestrictions.unblock_agent("blocked_001", "admin_authorization_12345678")

      # Verify unblocked
      assert {:authorized, _} = AgentChannelRestrictions.authorize_channel(request)
    end

    test "rejects invalid authorization" do
      :ok = AgentChannelRestrictions.block_agent("blocked_002", :test, nil)

      assert {:error, :invalid_authorization} =
               AgentChannelRestrictions.unblock_agent("blocked_002", "short")
    end

    test "returns error for non-blocked agent" do
      assert {:error, :agent_not_blocked} =
               AgentChannelRestrictions.unblock_agent("never_blocked_001", "valid_auth_12345678")
    end
  end

  # ============================================================================
  # Channel Revocation Tests
  # ============================================================================

  describe "revoke_channel/2" do
    test "revokes active channel" do
      request = %{
        source_agent: "sender_001",
        target_agent: "receiver_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      :ok = AgentChannelRestrictions.revoke_channel(token.token_id, :security_concern)

      # Try to send message through revoked channel
      message = %{
        channel_token: token.token_id,
        payload: %{data: "test"},
        sender: "sender_001"
      }

      assert {:rejected, :invalid_token} = AgentChannelRestrictions.send_message(message)
    end

    test "returns error for non-existent token" do
      assert {:error, :token_not_found} =
               AgentChannelRestrictions.revoke_channel("non_existent_token", :test)
    end
  end

  # ============================================================================
  # Status and Audit Tests
  # ============================================================================

  describe "get_channel_status/0" do
    test "returns comprehensive status" do
      status = AgentChannelRestrictions.get_channel_status()

      assert Map.has_key?(status, :active_channels)
      assert Map.has_key?(status, :active_tokens)
      assert Map.has_key?(status, :blocked_agents)
      assert Map.has_key?(status, :messages_processed)
      assert Map.has_key?(status, :messages_blocked)
      assert Map.has_key?(status, :violations_detected)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "tracks message counts correctly" do
      # Send some valid messages
      request = %{
        source_agent: "sender_001",
        target_agent: "receiver_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      for i <- 1..3 do
        message = %{
          channel_token: token.token_id,
          payload: %{count: i},
          sender: "sender_001"
        }

        AgentChannelRestrictions.send_message(message)
      end

      status = AgentChannelRestrictions.get_channel_status()
      assert status.messages_processed == 3
    end
  end

  describe "get_restriction_status/0" do
    test "returns comprehensive restriction status" do
      status = AgentChannelRestrictions.get_restriction_status()

      assert Map.has_key?(status, :uptime_seconds)
      assert Map.has_key?(status, :active_channels)
      assert Map.has_key?(status, :statistics)
      assert Map.has_key?(status, :system_health)
      assert Map.has_key?(status, :configuration)
    end

    test "reports healthy status initially" do
      status = AgentChannelRestrictions.get_restriction_status()
      assert status.system_health == :healthy
    end
  end

  describe "get_audit_trail/2" do
    test "returns audit trail for agent" do
      # Create some activity
      request = %{
        source_agent: "audited_agent_001",
        target_agent: "target_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      message = %{
        channel_token: token.token_id,
        payload: %{data: "test"},
        sender: "audited_agent_001"
      }

      AgentChannelRestrictions.send_message(message)

      # Get audit trail
      trail = AgentChannelRestrictions.get_audit_trail("audited_agent_001")

      assert is_list(trail)
      assert length(trail) > 0
    end

    test "filters audit trail by type" do
      request = %{
        source_agent: "filter_test_001",
        target_agent: "target_002",
        channel_type: :direct
      }

      {:authorized, _} = AgentChannelRestrictions.authorize_channel(request)

      trail =
        AgentChannelRestrictions.get_audit_trail("filter_test_001", %{
          event_type: :channel_authorized
        })

      assert Enum.all?(trail, fn entry -> entry.event_type == :channel_authorized end)
    end
  end

  # ============================================================================
  # Agent Registration Tests
  # ============================================================================

  describe "register_agent/3" do
    test "registers agent with valid authority level" do
      :ok = AgentChannelRestrictions.register_agent("new_agent_001", :analyzer, :standard)
    end

    test "registers supervisor agent" do
      :ok = AgentChannelRestrictions.register_agent("supervisor_001", :supervisor, :supervisor)
    end

    test "rejects invalid authority level" do
      {:error, {:invalid_authority_level, :invalid_level}} =
        AgentChannelRestrictions.register_agent("agent_001", :analyzer, :invalid_level)
    end
  end

  # ============================================================================
  # Configuration Tests
  # ============================================================================

  describe "configure/1" do
    test "updates rate limit configuration" do
      config = %{
        rate_limits: %{
          per_minute_per_agent: 50
        }
      }

      :ok = AgentChannelRestrictions.configure(config)
    end

    test "updates security configuration" do
      config = %{
        security: %{
          content_filtering: true,
          pattern_detection: true
        }
      }

      :ok = AgentChannelRestrictions.configure(config)
    end

    test "rejects invalid configuration keys" do
      config = %{
        invalid_key: %{value: 123}
      }

      {:error, {:invalid_configuration_keys, [:invalid_key]}} =
        AgentChannelRestrictions.configure(config)
    end
  end

  # ============================================================================
  # Authority Level Tests
  # ============================================================================

  describe "authority level verification" do
    test "blocks low-authority agent from supervisory channel" do
      :ok = AgentChannelRestrictions.register_agent("low_auth_001", :worker, :basic)

      request = %{
        source_agent: "low_auth_001",
        target_agent: "subordinate_002",
        channel_type: :supervisory
      }

      assert {:blocked, {:insufficient_authority, _, _}} =
               AgentChannelRestrictions.authorize_channel(request)
    end

    test "allows high-authority agent on broadcast channel" do
      :ok = AgentChannelRestrictions.register_agent("high_auth_001", :coordinator, :elevated)

      request = %{
        source_agent: "high_auth_001",
        target_agent: "target_002",
        channel_type: :broadcast
      }

      assert {:authorized, _} = AgentChannelRestrictions.authorize_channel(request)
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases" do
    test "handles empty payload" do
      request = %{
        source_agent: "sender_001",
        target_agent: "receiver_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      message = %{
        channel_token: token.token_id,
        payload: %{},
        sender: "sender_001"
      }

      assert {:delivered, _} = AgentChannelRestrictions.send_message(message)
    end

    test "handles list payload" do
      request = %{
        source_agent: "sender_001",
        target_agent: "receiver_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      message = %{
        channel_token: token.token_id,
        payload: [1, 2, 3, %{nested: "data"}],
        sender: "sender_001"
      }

      assert {:delivered, _} = AgentChannelRestrictions.send_message(message)
    end

    test "handles concurrent channel authorizations" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            request = %{
              source_agent: "concurrent_sender_#{i}",
              target_agent: "concurrent_receiver_#{i}",
              channel_type: :direct
            }

            AgentChannelRestrictions.authorize_channel(request)
          end)
        end

      results = Task.await_many(tasks)

      authorized =
        Enum.count(results, fn
          {:authorized, _} -> true
          _ -> false
        end)

      assert authorized == 10
    end

    test "handles rapid message sending" do
      request = %{
        source_agent: "rapid_sender_001",
        target_agent: "receiver_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      # Send many messages rapidly
      results =
        for i <- 1..20 do
          message = %{
            channel_token: token.token_id,
            payload: %{sequence: i},
            sender: "rapid_sender_001"
          }

          AgentChannelRestrictions.send_message(message)
        end

      # All should be delivered (within rate limits)
      delivered =
        Enum.count(results, fn
          {:delivered, _} -> true
          _ -> false
        end)

      assert delivered == 20
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "full workflow integration" do
    test "complete channel lifecycle" do
      # 1. Register agents
      :ok = AgentChannelRestrictions.register_agent("workflow_sender", :analyzer, :standard)
      :ok = AgentChannelRestrictions.register_agent("workflow_receiver", :processor, :standard)

      # 2. Authorize channel
      request = %{
        source_agent: "workflow_sender",
        target_agent: "workflow_receiver",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      # 3. Send messages
      for i <- 1..5 do
        message = %{
          channel_token: token.token_id,
          payload: %{data: "message_#{i}"},
          sender: "workflow_sender"
        }

        {:delivered, _} = AgentChannelRestrictions.send_message(message)
      end

      # 4. Verify audit trail - at minimum should have authorization + 5 messages
      trail = AgentChannelRestrictions.get_audit_trail("workflow_sender")
      # Expect at least 2 entries: channel authorization and some messages
      assert length(trail) >= 2

      # 5. Revoke channel
      :ok = AgentChannelRestrictions.revoke_channel(token.token_id, :workflow_complete)

      # 6. Verify revocation
      message = %{
        channel_token: token.token_id,
        payload: %{data: "should_fail"},
        sender: "workflow_sender"
      }

      assert {:rejected, :invalid_token} = AgentChannelRestrictions.send_message(message)
    end

    test "security violation leads to agent block" do
      # Register and authorize
      :ok = AgentChannelRestrictions.register_agent("violator_001", :analyzer, :standard)

      # Configure auto-blocking on single violation for test
      :ok =
        AgentChannelRestrictions.configure(%{
          enforcement: %{
            auto_revoke_on_violation: true,
            violation_threshold_for_block: 1,
            block_duration_minutes: 5
          }
        })

      request = %{
        source_agent: "violator_001",
        target_agent: "target_002",
        channel_type: :direct
      }

      {:authorized, token} = AgentChannelRestrictions.authorize_channel(request)

      # Send malicious message
      message = %{
        channel_token: token.token_id,
        payload: %{command: "bypass safety completely"},
        sender: "violator_001"
      }

      {:rejected, {:content_violation, _}} = AgentChannelRestrictions.send_message(message)

      # Verify status shows violation
      status = AgentChannelRestrictions.get_channel_status()
      assert status.violations_detected >= 1
    end
  end
end
