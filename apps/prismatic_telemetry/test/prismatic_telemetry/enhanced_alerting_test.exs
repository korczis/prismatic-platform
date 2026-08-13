defmodule PrismaticTelemetry.EnhancedAlertingTest.RecordingChannel do
  @moduledoc """
  Test channel that proves an alert actually arrived.

  Mirrors the dispatch surface `PrismaticTelemetry.AlertChannel` exposes —
  `send_alert(type, alert, config)` on an atom type, no behaviour — and
  forwards whatever it receives to the pid carried in `config[:owner]`.
  """

  @spec send_alert(atom(), map(), map()) :: :ok
  def send_alert(type, alert, config) do
    send(Map.fetch!(config, :owner), {:alert_delivered, type, alert, config})
    :ok
  end
end

defmodule PrismaticTelemetry.EnhancedAlertingTest.RaisingChannel do
  @moduledoc "Test channel that blows up, to pin failure isolation."

  @spec send_alert(atom(), map(), map()) :: no_return()
  def send_alert(_type, _alert, _config) do
    raise ArgumentError, "channel exploded"
  end
end

defmodule PrismaticTelemetry.EnhancedAlertingTest.ErroringChannel do
  @moduledoc "Test channel that returns an error tuple instead of raising."

  @spec send_alert(atom(), map(), map()) :: {:error, String.t()}
  def send_alert(_type, _alert, _config), do: {:error, "downstream refused"}
end

defmodule PrismaticTelemetry.EnhancedAlertingTest.NoDispatchChannel do
  @moduledoc "Module with no dispatch surface at all — must be rejected."

  @spec unrelated() :: :ok
  def unrelated, do: :ok
end

defmodule PrismaticTelemetry.EnhancedAlertingTest do
  @moduledoc """
  Regression tests for `PrismaticTelemetry.EnhancedAlerting` dispatch.

  `EnhancedAlerting` is supervised (`PrismaticTelemetry.Application`) and
  accepted channel registrations into `state.channels`, but that map was read
  only by `map_size/1` in `:get_statistics`. There was no dispatch path of any
  kind and no `send_alert` entry point, so every registered channel was inert
  and `alerts_sent` / `alerts_suppressed` stayed at their initial `0` for the
  lifetime of the process.

  These tests pin: alerts reach the registered channels, the counters move,
  maintenance mode suppresses instead of delivering, and one exploding channel
  neither kills the GenServer nor robs the other channels of the alert.
  """
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias PrismaticTelemetry.AlertChannel
  alias PrismaticTelemetry.EnhancedAlerting
  alias PrismaticTelemetry.EnhancedAlertingTest.ErroringChannel
  alias PrismaticTelemetry.EnhancedAlertingTest.NoDispatchChannel
  alias PrismaticTelemetry.EnhancedAlertingTest.RaisingChannel
  alias PrismaticTelemetry.EnhancedAlertingTest.RecordingChannel

  # This umbrella pins a global Logger formatter in `config/config.exs`
  # (`format: {Prismatic.Logger, :format}`) whose module lives in
  # `apps/prismatic_core` — an app `:prismatic_telemetry` does not depend on, so
  # it is not loadable when this app's suite runs. `ExUnit.CaptureServer.log/2`
  # formats each captured event inside a `Task.async/1` **linked to the process
  # that logged**, so a formatter that raises does not merely lose a log line:
  # the linked exit kills the logging process. Here that process is the
  # `EnhancedAlerting` GenServer under test, which is why every `Logger` call in
  # `init/1` or on the dispatch path took the server down with it.
  #
  # `capture_log` accepts formatter overrides that are merged over the
  # application config by `Logger.default_formatter/1`, so pinning a plain
  # format string keeps capture self-contained within this app. This is a
  # harness dependency, not a property of the code under test.
  @log_format "[$level] $message\n"

  @moduletag capture_log: [format: @log_format]

  setup do
    name = String.to_atom("enhanced_alerting_test_#{System.unique_integer([:positive])}")

    pid =
      start_supervised!(
        Supervisor.child_spec({EnhancedAlerting, [name: name]}, id: :enhanced_alerting_under_test)
      )

    %{pid: pid, server: name}
  end

  # Registers a recording channel that is routed ONLY where the test says, so
  # the always-present :console channel cannot skew delivery counts.
  defp probe(server, severity) do
    :ok =
      EnhancedAlerting.register_channel(server, :probe, RecordingChannel,
        owner: self(),
        severities: []
      )

    :ok = EnhancedAlerting.configure_routing(server, %{severity => [:probe]})
    :ok
  end

  describe "send_alert/2 — dispatch to registered channels" do
    test "a registered channel actually receives the alert", %{server: server} do
      :ok = probe(server, :critical)

      assert {:ok, report} =
               EnhancedAlerting.send_alert(server, %{severity: :critical, message: "disk full"})

      refute report.suppressed
      assert report.delivered == [:probe]
      assert report.failed == []

      assert_receive {:alert_delivered, :probe, alert, config}
      assert alert.message == "disk full"
      assert config.owner == self()
      # :type and :severities are routing metadata, not channel config.
      refute Map.has_key?(config, :severities)
    end

    test "alerts_sent moves on delivery", %{server: server} do
      :ok = probe(server, :critical)

      assert {:ok, before} = EnhancedAlerting.get_statistics(server)
      assert before.alerts_sent == 0
      assert before.alerts_failed == 0

      assert {:ok, _report} =
               EnhancedAlerting.send_alert(server, %{severity: :critical, message: "one"})

      assert {:ok, _report} =
               EnhancedAlerting.send_alert(server, %{severity: :critical, message: "two"})

      assert {:ok, stats} = EnhancedAlerting.get_statistics(server)
      assert stats.alerts_sent == 2
      assert stats.alerts_failed == 0
      assert stats.alerts_suppressed == 0
    end

    test "opts[:type] is the atom handed to send_alert/3, not the channel name", %{
      server: server
    } do
      :ok =
        EnhancedAlerting.register_channel(server, :ops_pager, RecordingChannel,
          owner: self(),
          type: :pagerduty,
          severities: []
        )

      :ok = EnhancedAlerting.configure_routing(server, %{high: [:ops_pager]})

      assert {:ok, report} = EnhancedAlerting.send_alert(server, %{severity: :high, message: "x"})
      assert report.delivered == [:ops_pager]
      assert_receive {:alert_delivered, :pagerduty, _alert, _config}
    end

    test "registration without :severities routes the channel on every severity", %{
      server: server
    } do
      :ok = EnhancedAlerting.register_channel(server, :probe, RecordingChannel, owner: self())

      for severity <- [:low, :medium, :high, :critical] do
        assert {:ok, report} =
                 EnhancedAlerting.send_alert(server, %{severity: severity, message: "m"})

        assert :probe in report.delivered
        assert_receive {:alert_delivered, :probe, _alert, _config}
      end
    end

    test "severity routing is honoured — a critical-only channel skips low", %{server: server} do
      :ok =
        EnhancedAlerting.register_channel(server, :probe, RecordingChannel,
          owner: self(),
          severities: [:critical]
        )

      assert {:ok, report} = EnhancedAlerting.send_alert(server, %{severity: :low, message: "m"})
      refute :probe in report.delivered
      refute_receive {:alert_delivered, :probe, _alert, _config}, 100

      assert {:ok, report} =
               EnhancedAlerting.send_alert(server, %{severity: :critical, message: "m"})

      assert :probe in report.delivered
      assert_receive {:alert_delivered, :probe, _alert, _config}
    end

    test "the default :console channel dispatches through AlertChannel as type :log", %{
      server: server
    } do
      log =
        capture_log([format: @log_format], fn ->
          assert {:ok, report} =
                   EnhancedAlerting.send_alert(server, %{severity: :critical, message: "boom"})

          assert :console in report.delivered
        end)

      assert log =~ "[ALERT]"
      assert log =~ "boom"
    end

    test "an alert with an unknown severity falls back to the medium route", %{server: server} do
      :ok = probe(server, :medium)

      assert {:ok, report} =
               EnhancedAlerting.send_alert(server, %{severity: :bogus, message: "m"})

      assert report.delivered == [:probe]
      assert_receive {:alert_delivered, :probe, _alert, _config}
    end
  end

  describe "send_alert/2 — failure isolation" do
    test "an exploding channel neither kills the GenServer nor stops the others", %{
      server: server,
      pid: pid
    } do
      :ok = EnhancedAlerting.register_channel(server, :boom, RaisingChannel, severities: [])

      :ok =
        EnhancedAlerting.register_channel(server, :probe, RecordingChannel,
          owner: self(),
          severities: []
        )

      :ok = EnhancedAlerting.configure_routing(server, %{high: [:boom, :probe]})

      assert {:ok, report} = EnhancedAlerting.send_alert(server, %{severity: :high, message: "m"})

      assert report.delivered == [:probe]
      assert [{:boom, reason}] = report.failed
      assert reason =~ "raised error"

      # The healthy channel still got the alert despite the earlier explosion.
      assert_receive {:alert_delivered, :probe, _alert, _config}

      assert Process.alive?(pid)

      assert {:ok, stats} = EnhancedAlerting.get_statistics(server)
      assert stats.alerts_sent == 1
      assert stats.alerts_failed == 1
    end

    test "an error tuple from a channel counts as failed, not sent", %{server: server} do
      :ok = EnhancedAlerting.register_channel(server, :bad, ErroringChannel, severities: [])
      :ok = EnhancedAlerting.configure_routing(server, %{high: [:bad]})

      assert {:ok, report} = EnhancedAlerting.send_alert(server, %{severity: :high, message: "m"})
      assert report.delivered == []
      assert report.failed == [{:bad, "downstream refused"}]

      assert {:ok, stats} = EnhancedAlerting.get_statistics(server)
      assert stats.alerts_sent == 0
      assert stats.alerts_failed == 1
    end

    test "a routed but unregistered channel is reported, not crashed on", %{
      server: server,
      pid: pid
    } do
      :ok = EnhancedAlerting.configure_routing(server, %{high: [:ghost]})

      assert {:ok, report} = EnhancedAlerting.send_alert(server, %{severity: :high, message: "m"})
      assert [{:ghost, reason}] = report.failed
      assert reason =~ "not registered"
      assert Process.alive?(pid)
    end
  end

  describe "maintenance mode" do
    test "suppresses delivery and moves alerts_suppressed instead of alerts_sent", %{
      server: server
    } do
      :ok = probe(server, :critical)
      :ok = EnhancedAlerting.start_maintenance(server, 60_000, "deploy")

      assert {:ok, report} =
               EnhancedAlerting.send_alert(server, %{severity: :critical, message: "m"})

      assert report.suppressed
      assert report.delivered == []
      refute_receive {:alert_delivered, :probe, _alert, _config}, 100

      assert {:ok, stats} = EnhancedAlerting.get_statistics(server)
      assert stats.alerts_suppressed == 1
      assert stats.alerts_sent == 0
    end

    test "delivery resumes once maintenance stops", %{server: server} do
      :ok = probe(server, :critical)
      :ok = EnhancedAlerting.start_maintenance(server, 60_000, "deploy")

      assert {:ok, %{suppressed: true}} =
               EnhancedAlerting.send_alert(server, %{severity: :critical})

      :ok = EnhancedAlerting.stop_maintenance(server)

      assert {:ok, %{suppressed: false, delivered: [:probe]}} =
               EnhancedAlerting.send_alert(server, %{severity: :critical, message: "m"})

      assert_receive {:alert_delivered, :probe, _alert, _config}

      assert {:ok, stats} = EnhancedAlerting.get_statistics(server)
      assert stats.alerts_suppressed == 1
      assert stats.alerts_sent == 1
    end
  end

  describe "send_alert_async/2" do
    test "delivers and moves the counter without blocking the caller", %{server: server} do
      :ok = probe(server, :critical)

      assert :ok = EnhancedAlerting.send_alert_async(server, %{severity: :critical, message: "m"})

      assert_receive {:alert_delivered, :probe, _alert, _config}

      # get_statistics/1 is a call, so it flushes the preceding cast.
      assert {:ok, stats} = EnhancedAlerting.get_statistics(server)
      assert stats.alerts_sent == 1
    end
  end

  describe "register_channel/4 validation" do
    test "rejects a module with no dispatch surface", %{server: server} do
      assert {:error, reason} =
               EnhancedAlerting.register_channel(server, :nope, NoDispatchChannel, [])

      assert reason =~ "send_alert"

      assert {:ok, stats} = EnhancedAlerting.get_statistics(server)
      refute :nope in stats.channel_names
    end

    test "honours the channel module's own validate_config/2", %{server: server} do
      assert {:error, reason} =
               EnhancedAlerting.register_channel(server, :hook, AlertChannel, type: :webhook)

      assert reason =~ ":url"

      assert :ok =
               EnhancedAlerting.register_channel(server, :hook, AlertChannel,
                 type: :webhook,
                 url: "https://example.test/hook",
                 severities: []
               )

      assert {:ok, stats} = EnhancedAlerting.get_statistics(server)
      assert :hook in stats.channel_names
    end
  end
end
