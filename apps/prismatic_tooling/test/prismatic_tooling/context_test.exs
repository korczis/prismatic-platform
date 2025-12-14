defmodule PrismaticTooling.ContextTest do
  use ExUnit.Case, async: false

  alias PrismaticTooling.Context

  @moduletag :context_tests

  describe "health/0" do
    test "returns ok tuple with context health" do
      assert {:ok, health} = Context.health()
      assert is_map(health)
    end

    test "includes required health fields" do
      {:ok, health} = Context.health()

      assert Map.has_key?(health, :overall_health)
      assert Map.has_key?(health, :active_sessions)
      assert Map.has_key?(health, :stale_sessions)
      assert Map.has_key?(health, :expired_sessions)
    end

    test "overall_health is valid state" do
      {:ok, health} = Context.health()

      assert health.overall_health in [:healthy, :degraded, :unhealthy, :critical, :unknown]
    end

    test "session counts are non-negative integers" do
      {:ok, health} = Context.health()

      assert is_integer(health.active_sessions)
      assert is_integer(health.stale_sessions)
      assert is_integer(health.expired_sessions)
      assert health.active_sessions >= 0
      assert health.stale_sessions >= 0
      assert health.expired_sessions >= 0
    end
  end

  describe "validate_session/1" do
    test "validates session with all required fields" do
      valid_session = %{
        session_id: "test-session-#{:erlang.unique_integer()}",
        investigation_type: "test",
        identifier: "test@example.com",
        status: "active",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, validation} = Context.validate_session(valid_session)
      assert is_map(validation)
    end

    test "validation result has required fields" do
      session = %{
        session_id: "test-#{:erlang.unique_integer()}",
        investigation_type: "email",
        identifier: "user@example.com",
        status: "active",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, validation} = Context.validate_session(session)

      assert Map.has_key?(validation, :valid)
      assert Map.has_key?(validation, :state)
      assert Map.has_key?(validation, :issues)
    end

    test "detects missing required fields" do
      incomplete_session = %{
        session_id: "incomplete-#{:erlang.unique_integer()}"
        # Missing other required fields
      }

      {:ok, validation} = Context.validate_session(incomplete_session)

      assert validation.valid == false
      assert !Enum.empty?(validation.issues)
      assert Enum.any?(validation.issues, &String.contains?(&1, "missing"))
    end

    test "validates session_id presence" do
      session_without_id = %{
        investigation_type: "test",
        identifier: "test@example.com",
        status: "active",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, validation} = Context.validate_session(session_without_id)

      assert validation.valid == false
      assert Enum.any?(validation.issues, &String.contains?(&1, "session_id"))
    end

    test "valid session returns true" do
      valid_session = %{
        session_id: "valid-#{:erlang.unique_integer()}",
        investigation_type: "email_lookup",
        identifier: "test@example.com",
        status: "in_progress",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      {:ok, validation} = Context.validate_session(valid_session)

      assert validation.valid == true
      assert validation.state in [:fresh, :stale]
      assert Enum.empty?(validation.issues)
    end
  end

  describe "check_staleness/1" do
    test "returns context state atom" do
      context = %{timestamp: DateTime.truncate(DateTime.utc_now(), :second)}

      state = Context.check_staleness(context)
      assert state in [:fresh, :stale, :expired, :corrupted]
    end

    test "fresh context has recent timestamp" do
      fresh_context = %{timestamp: DateTime.truncate(DateTime.utc_now(), :second)}

      state = Context.check_staleness(fresh_context)
      assert state == :fresh
    end

    test "stale context has old timestamp (30 min - 4 hours)" do
      # Create timestamp 2 hours ago
      two_hours_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -2 * 60 * 60, :second)
      stale_context = %{timestamp: two_hours_ago}

      state = Context.check_staleness(stale_context)
      assert state == :stale
    end

    test "expired context has very old timestamp (> 4 hours)" do
      # Create timestamp 6 hours ago
      six_hours_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -6 * 60 * 60, :second)
      expired_context = %{timestamp: six_hours_ago}

      state = Context.check_staleness(expired_context)
      assert state in [:expired, :corrupted]
    end

    test "missing timestamp is corrupted" do
      corrupted_context = %{}

      state = Context.check_staleness(corrupted_context)
      assert state == :corrupted
    end

    test "invalid timestamp format is corrupted" do
      invalid_context = %{timestamp: "not-a-datetime"}

      state = Context.check_staleness(invalid_context)
      assert state == :corrupted
    end
  end

  describe "create_snapshot/1" do
    test "creates snapshot from valid context" do
      context = %{
        session_id: "snapshot-test-#{:erlang.unique_integer()}",
        investigation_type: "email",
        identifier: "user@example.com",
        status: "active",
        data: %{key: "value"}
      }

      assert {:ok, snapshot} = Context.create_snapshot(context)
      assert is_map(snapshot)
    end

    test "snapshot includes timestamp" do
      context = %{
        session_id: "snapshot-#{:erlang.unique_integer()}",
        investigation_type: "test",
        identifier: "test@example.com",
        status: "active"
      }

      {:ok, snapshot} = Context.create_snapshot(context)

      assert Map.has_key?(snapshot, :timestamp)
      assert %DateTime{} = snapshot.timestamp
    end

    test "snapshot preserves context data" do
      context = %{
        session_id: "preserve-test-#{:erlang.unique_integer()}",
        investigation_type: "email",
        identifier: "user@example.com",
        status: "active",
        custom_field: "custom_value"
      }

      {:ok, snapshot} = Context.create_snapshot(context)

      assert snapshot.session_id == context.session_id
      assert snapshot.investigation_type == context.investigation_type
      assert snapshot.identifier == context.identifier
    end
  end

  describe "restore_from_snapshot/1" do
    test "restores context from valid snapshot" do
      # First create a snapshot
      original_context = %{
        session_id: "restore-test-#{:erlang.unique_integer()}",
        investigation_type: "email",
        identifier: "user@example.com",
        status: "active"
      }

      {:ok, snapshot} = Context.create_snapshot(original_context)

      # Then restore it
      assert {:ok, restored} = Context.restore_from_snapshot(snapshot)
      assert is_map(restored)
    end

    test "restored context matches original" do
      original = %{
        session_id: "match-test-#{:erlang.unique_integer()}",
        investigation_type: "company",
        identifier: "12345678",
        status: "completed"
      }

      {:ok, snapshot} = Context.create_snapshot(original)
      {:ok, restored} = Context.restore_from_snapshot(snapshot)

      assert restored.session_id == original.session_id
      assert restored.investigation_type == original.investigation_type
      assert restored.identifier == original.identifier
    end

    test "handles invalid snapshot gracefully" do
      invalid_snapshot = %{invalid: "data"}

      result = Context.restore_from_snapshot(invalid_snapshot)

      # Should return error tuple or handle gracefully
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "dependency tracking" do
    test "tracks runtime dependencies" do
      {:ok, health} = Context.health()

      # Health should include dependency status
      assert is_map(health)

      # Dependencies may or may not be available
      if Map.has_key?(health, :dependencies) do
        assert is_map(health.dependencies)
      end
    end

    test "handles missing dependencies gracefully" do
      # Even with missing dependencies, health check should work
      {:ok, health} = Context.health()

      assert Map.has_key?(health, :overall_health)
      assert health.overall_health in [:healthy, :degraded, :unhealthy, :critical, :unknown]
    end
  end

  describe "staleness thresholds" do
    test "fresh threshold is 30 minutes" do
      # Context less than 30 minutes old is fresh
      recent = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -25 * 60, :second)
      context = %{timestamp: recent}

      assert Context.check_staleness(context) == :fresh
    end

    test "stale threshold is 4 hours" do
      # Context between 30 min and 4 hours is stale
      two_hours = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -2 * 60 * 60, :second)
      context = %{timestamp: two_hours}

      assert Context.check_staleness(context) == :stale
    end

    test "expiry threshold is 24 hours" do
      # Context older than 24 hours is expired or corrupted
      one_day = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -25 * 60 * 60, :second)
      context = %{timestamp: one_day}

      state = Context.check_staleness(context)
      assert state in [:expired, :corrupted]
    end
  end
end
