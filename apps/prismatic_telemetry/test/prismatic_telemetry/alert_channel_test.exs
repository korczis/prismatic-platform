defmodule PrismaticTelemetry.AlertChannelTest do
  @moduledoc """
  Regression tests for the `PrismaticTelemetry.AlertChannel` catch-all clauses.

  `validate_config/2` and `send_alert/3` previously had their intended
  catch-all clauses defined under misspelled names (`validateconfig/2` and
  `sendalert/3`). That made them zero-caller functions and left the real
  functions with no fallback clause, so any unknown channel type raised
  `FunctionClauseError`. Since `validate_config/2` is called from
  `PrismaticTelemetry.AlertManager`'s `{:configure_channel, ...}`
  `handle_call/3`, a bad channel type crashed a supervised GenServer instead
  of returning an error tuple to the caller.

  These tests pin the fallback behaviour for unknown channel types.
  """
  use ExUnit.Case, async: true


  alias PrismaticTelemetry.AlertChannel

  describe "validate_config/2 — unknown channel type" do
    test "returns an error tuple instead of raising FunctionClauseError" do
      assert {:error, reason} = AlertChannel.validate_config(:slack, %{webhook: "https://x"})
      assert reason =~ "unsupported channel type"
      assert reason =~ ":slack"
    end

    test "falls back for every unknown atom, not just :slack" do
      for channel_type <- [:slack, :sms, :teams, :unknown] do
        assert {:error, _reason} = AlertChannel.validate_config(channel_type, %{})
      end
    end

    test "exports validate_config/2 and no misspelled validateconfig/2" do
      exports = AlertChannel.__info__(:functions)

      assert {:validate_config, 2} in exports
      refute Keyword.has_key?(exports, :validateconfig)
    end
  end

  describe "send_alert/3 — unknown channel type" do
    test "returns :ok instead of raising FunctionClauseError" do
      alert = %{id: "alert-1", level: :critical, message: "disk full"}

      assert :ok = AlertChannel.send_alert(:slack, alert, %{})
    end

    test "falls back for every unknown atom, not just :slack" do
      alert = %{id: "alert-2", level: :warning, message: "high latency"}

      for channel_type <- [:slack, :sms, :teams, :unknown] do
        assert :ok = AlertChannel.send_alert(channel_type, alert, %{})
      end
    end

    test "exports send_alert/3 and no misspelled sendalert/3" do
      exports = AlertChannel.__info__(:functions)

      assert {:send_alert, 3} in exports
      refute Keyword.has_key?(exports, :sendalert)
    end
  end

  describe "known channel types still behave as before" do
    test "validate_config/2 accepts :log and rejects incomplete :webhook config" do
      assert :ok = AlertChannel.validate_config(:log, %{})
      assert {:error, reason} = AlertChannel.validate_config(:webhook, %{})
      assert reason =~ ":url"
      assert :ok = AlertChannel.validate_config(:webhook, %{url: "https://example.test/hook"})
    end

    test "validate_config/2 enforces :to for :email and :routing_key for :pagerduty" do
      assert {:error, email_reason} = AlertChannel.validate_config(:email, %{})
      assert email_reason =~ ":to"
      assert :ok = AlertChannel.validate_config(:email, %{to: "ops@example.test"})

      assert {:error, pd_reason} = AlertChannel.validate_config(:pagerduty, %{})
      assert pd_reason =~ ":routing_key"
      assert :ok = AlertChannel.validate_config(:pagerduty, %{routing_key: "rk-1"})
    end

    # No capture_log here. This umbrella configures a global Logger formatter
    # (Prismatic.Logger.format/4) that lives in another app and is not loaded in
    # this app's test env, so capturing a log inside prismatic_telemetry raises
    # UndefinedFunctionError from the formatter — a property of the harness, not
    # of the code under test. The reachable assertion is the return value.
    test "send_alert/3 on :log returns :ok for a known channel" do
      alert = %{id: "alert-3", level: :critical, message: "database unreachable"}

      assert :ok = AlertChannel.send_alert(:log, alert, %{})
    end
  end
end
