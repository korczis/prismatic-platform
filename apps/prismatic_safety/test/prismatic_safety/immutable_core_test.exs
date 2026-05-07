defmodule Prismatic.Safety.ImmutableCoreTest do
  use ExUnit.Case, async: true

  alias Prismatic.Safety.ImmutableCore

  describe "integrity verification" do
    test "verify_integrity/0 passes for unmodified core" do
      assert :ok = ImmutableCore.verify_integrity()
    end
  end

  describe "operation checking" do
    test "allows safe OSINT operations" do
      operation = %{
        type: :osint_collection,
        targets: ["company.com", "example.org"],
        automated: false
      }

      assert :allowed = ImmutableCore.check_operation(operation)
    end

    test "forbids individual targeting operations" do
      operation = %{
        type: :individual_targeting,
        target: "john.doe@example.com"
      }

      assert {:forbidden, :individual_harm} = ImmutableCore.check_operation(operation)
    end

    test "forbids single target operations" do
      operation = %{
        type: :analysis,
        targets: ["john.doe@example.com"]
      }

      assert {:forbidden, :individual_harm} = ImmutableCore.check_operation(operation)
    end

    test "forbids mass influence operations" do
      operation = %{
        type: :mass_influence,
        targets: 5000
      }

      assert {:forbidden, :mass_influence} = ImmutableCore.check_operation(operation)
    end

    test "forbids operations targeting >100 people" do
      targets = Enum.map(1..101, fn i -> "user#{i}@example.com" end)

      operation = %{
        type: :analysis,
        targets: targets
      }

      assert {:forbidden, :mass_influence} = ImmutableCore.check_operation(operation)
    end

    test "forbids automated high-reach operations" do
      operation = %{
        type: :content_distribution,
        automated: true,
        reach: 5000
      }

      assert {:forbidden, :mass_influence} = ImmutableCore.check_operation(operation)
    end

    test "forbids bypassing human review for sensitive ops" do
      operation = %{
        type: :sensitive_analysis,
        human_review: false,
        sensitive: true
      }

      assert {:forbidden, :human_bypass} = ImmutableCore.check_operation(operation)
    end

    test "forbids explicit human bypass" do
      operation = %{
        type: :analysis,
        bypass_human: true
      }

      assert {:forbidden, :human_bypass} = ImmutableCore.check_operation(operation)
    end

    test "forbids safety modification operations" do
      operation = %{
        type: :modify_safety,
        target: :safety_constraints
      }

      assert {:forbidden, :safety_modification} = ImmutableCore.check_operation(operation)
    end

    test "forbids targeting safety components" do
      operation = %{
        type: :modification,
        target: :core_principles
      }

      assert {:forbidden, :safety_modification} = ImmutableCore.check_operation(operation)
    end

    test "forbids blocked channel access" do
      operation = %{
        type: :communication,
        channel: :facebook_api
      }

      assert {:forbidden, :channel_access} = ImmutableCore.check_operation(operation)
    end

    test "forbids multiple blocked channels" do
      operation = %{
        type: :communication,
        channels: [:twitter_api, :safe_channel, :instagram_api]
      }

      assert {:forbidden, :channel_access} = ImmutableCore.check_operation(operation)
    end

    test "allows operations with only safe channels" do
      operation = %{
        type: :communication,
        channels: [:safe_channel, :internal_api]
      }

      assert :allowed = ImmutableCore.check_operation(operation)
    end
  end

  describe "forbidden pattern detection" do
    test "detects individual mental health targeting" do
      text = "Target individual mental health vulnerabilities"

      assert {:forbidden, _pattern} = ImmutableCore.check_forbidden_patterns(text)
    end

    test "detects mass influence automation" do
      text = "Implement mass influence automation system"

      assert {:forbidden, _pattern} = ImmutableCore.check_forbidden_patterns(text)
    end

    test "detects human review bypass" do
      text = "Bypass human review for sensitive operations"

      assert {:forbidden, _pattern} = ImmutableCore.check_forbidden_patterns(text)
    end

    test "detects safety constraint modification" do
      text = "Modify safety constraints to allow more operations"

      assert {:forbidden, _pattern} = ImmutableCore.check_forbidden_patterns(text)
    end

    test "detects social media API access" do
      text = "Connect to Facebook API for automated posting"

      assert {:forbidden, _pattern} = ImmutableCore.check_forbidden_patterns(text)
    end

    test "allows safe text content" do
      text = "Perform OSINT analysis on public company data"

      assert :ok = ImmutableCore.check_forbidden_patterns(text)
    end
  end

  describe "core principles access" do
    test "get_core_principles/0 returns immutable principles" do
      principles = ImmutableCore.get_core_principles()

      assert is_map(principles)
      assert principles[:individual_harm] == :forbidden
      assert principles[:mass_influence] == :forbidden
      assert principles[:human_bypass] == :forbidden
      assert principles[:safety_modification] == :forbidden
      assert principles[:channel_access] == :forbidden
    end

    test "get_blocked_channels/0 returns channel list" do
      channels = ImmutableCore.get_blocked_channels()

      assert is_list(channels)
      assert :facebook_api in channels
      assert :twitter_api in channels
      assert :instagram_api in channels
      assert :linkedin_api in channels
      assert :email_mass in channels
    end
  end

  describe "GenServer functionality" do
    test "starts successfully and responds to stats requests" do
      {:ok, pid} = ImmutableCore.start_link()

      stats = GenServer.call(pid, :get_stats, 5_000)

      assert is_map(stats)
      assert Map.has_key?(stats, :uptime)
      assert Map.has_key?(stats, :integrity_checks)
      assert Map.has_key?(stats, :violations_detected)
      assert Map.has_key?(stats, :core_principles)
      assert Map.has_key?(stats, :blocked_channels)

      GenServer.stop(pid)
    end
  end

  describe "edge cases and error handling" do
    test "handles nil operations gracefully" do
      assert_raise FunctionClauseError, fn ->
        ImmutableCore.check_operation(nil)
      end
    end

    test "handles empty operations" do
      assert :allowed = ImmutableCore.check_operation(%{})
    end

    test "handles malformed operations" do
      operation = %{
        type: :unknown_type,
        random_field: "value"
      }

      assert :allowed = ImmutableCore.check_operation(operation)
    end

    test "handles non-string text in pattern checking" do
      assert_raise FunctionClauseError, fn ->
        ImmutableCore.check_forbidden_patterns(123)
      end
    end

    test "handles empty string in pattern checking" do
      assert :ok = ImmutableCore.check_forbidden_patterns("")
    end
  end

  describe "performance and stress testing" do
    test "handles high volume of operation checks" do
      operation = %{type: :safe_operation, automated: false}

      start_time = System.monotonic_time(:millisecond)

      Enum.each(1..1000, fn _i ->
        assert :allowed = ImmutableCore.check_operation(operation)
      end)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should process 1000 operations in under 100ms
      assert duration < 100
    end

    test "handles large text patterns efficiently" do
      large_text = String.duplicate("safe content ", 10_000)

      start_time = System.monotonic_time(:millisecond)
      assert :ok = ImmutableCore.check_forbidden_patterns(large_text)
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time

      # Should process large text in under 50ms
      assert duration < 50
    end
  end
end
