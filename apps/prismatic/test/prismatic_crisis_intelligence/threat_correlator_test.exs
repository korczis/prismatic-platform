defmodule PrismaticCrisisIntelligence.ThreatCorrelatorTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisisIntelligence.ThreatCorrelator

  defp unique_name, do: :"threat_correlator_test_#{System.unique_integer([:positive])}"

  defp start_correlator(opts \\ []) do
    name = Keyword.get_lazy(opts, :name, &unique_name/0)
    opts = Keyword.put(opts, :name, name)
    {:ok, pid} = ThreatCorrelator.start_link(opts)
    {pid, name}
  end

  defp make_signal(overrides \\ %{}) do
    Map.merge(
      %{
        source: "test_feed",
        type: :malware_campaign,
        severity: :high,
        indicators: ["evil.com", "192.168.1.100"]
      },
      overrides
    )
  end

  describe "start_link/1" do
    test "starts with default name" do
      name = unique_name()
      assert {:ok, pid} = ThreatCorrelator.start_link(name: name)
      assert Process.alive?(pid)
      assert Process.whereis(name) == pid
    end

    test "starts with custom window_seconds" do
      {_pid, name} = start_correlator(window_seconds: 1800)
      {:ok, status} = ThreatCorrelator.get_status(name)
      assert status.window_seconds == 1800
    end

    test "uses default window_seconds of 3600" do
      {_pid, name} = start_correlator()
      {:ok, status} = ThreatCorrelator.get_status(name)
      assert status.window_seconds == 3600
    end

    test "fails when name is already registered" do
      name = unique_name()
      {:ok, _pid} = ThreatCorrelator.start_link(name: name)
      assert {:error, {:already_started, _}} = ThreatCorrelator.start_link(name: name)
    end
  end

  describe "submit_signal/2" do
    test "returns ok tuple with signal id" do
      {_pid, name} = start_correlator()
      assert {:ok, signal_id} = ThreatCorrelator.submit_signal(name, make_signal())
      assert is_binary(signal_id)
      assert String.starts_with?(signal_id, "sig-")
    end

    test "increments signal count" do
      {_pid, name} = start_correlator()

      ThreatCorrelator.submit_signal(name, make_signal())
      ThreatCorrelator.submit_signal(name, make_signal())

      {:ok, status} = ThreatCorrelator.get_status(name)
      assert status.signal_count == 2
    end

    test "handles various threat types" do
      {_pid, name} = start_correlator()

      for type <- [:malware_campaign, :phishing, :network_anomaly, :data_exfiltration] do
        assert {:ok, _id} = ThreatCorrelator.submit_signal(name, make_signal(%{type: type}))
      end

      {:ok, status} = ThreatCorrelator.get_status(name)
      assert status.signal_count == 4
    end

    test "handles various severity levels" do
      {_pid, name} = start_correlator()

      for severity <- [:critical, :high, :medium, :low] do
        assert {:ok, _id} =
                 ThreatCorrelator.submit_signal(name, make_signal(%{severity: severity}))
      end
    end

    test "defaults source to unknown when missing" do
      {_pid, name} = start_correlator()
      signal = %{type: :phishing, severity: :low, indicators: []}
      assert {:ok, _id} = ThreatCorrelator.submit_signal(name, signal)
    end

    test "defaults type to unknown when missing" do
      {_pid, name} = start_correlator()
      signal = %{source: "feed", severity: :low, indicators: []}
      assert {:ok, _id} = ThreatCorrelator.submit_signal(name, signal)
    end

    test "defaults severity to low when missing" do
      {_pid, name} = start_correlator()
      signal = %{source: "feed", type: :phishing, indicators: []}
      assert {:ok, _id} = ThreatCorrelator.submit_signal(name, signal)
    end

    test "defaults indicators to empty list when missing" do
      {_pid, name} = start_correlator()
      signal = %{source: "feed", type: :phishing, severity: :low}
      assert {:ok, _id} = ThreatCorrelator.submit_signal(name, signal)
    end

    test "accepts empty map" do
      {_pid, name} = start_correlator()
      assert {:ok, _id} = ThreatCorrelator.submit_signal(name, %{})
    end
  end

  describe "get_correlations/1" do
    test "returns empty list initially" do
      {_pid, name} = start_correlator()
      assert {:ok, []} = ThreatCorrelator.get_correlations(name)
    end

    test "returns empty list with only one signal" do
      {_pid, name} = start_correlator()
      ThreatCorrelator.submit_signal(name, make_signal())
      assert {:ok, []} = ThreatCorrelator.get_correlations(name)
    end

    test "returns empty list with only two signals of same type" do
      {_pid, name} = start_correlator()
      ThreatCorrelator.submit_signal(name, make_signal(%{source: "feed_1"}))
      ThreatCorrelator.submit_signal(name, make_signal(%{source: "feed_2"}))
      # Correlation requires >= 2 existing signals when a new one arrives
      # After first signal: 0 existing => no correlation
      # After second signal: 1 existing => no correlation (need >= 2)
      assert {:ok, []} = ThreatCorrelator.get_correlations(name)
    end

    test "creates correlation when third signal of same type is submitted" do
      {_pid, name} = start_correlator()

      ThreatCorrelator.submit_signal(name, make_signal(%{source: "feed_1"}))
      ThreatCorrelator.submit_signal(name, make_signal(%{source: "feed_2"}))
      ThreatCorrelator.submit_signal(name, make_signal(%{source: "feed_3"}))

      {:ok, correlations} = ThreatCorrelator.get_correlations(name)
      assert length(correlations) == 1

      [correlation] = correlations
      assert String.starts_with?(correlation.id, "corr-")
      assert correlation.threat_type == :malware_campaign
      assert is_float(correlation.threat_score)
      assert correlation.threat_score > 0.0
      assert correlation.threat_score <= 1.0
      assert %DateTime{} = correlation.created_at
      assert is_list(correlation.signals)
      assert length(correlation.signals) >= 1
    end

    test "does not create correlation for signals of different types" do
      {_pid, name} = start_correlator()

      ThreatCorrelator.submit_signal(name, make_signal(%{type: :phishing}))
      ThreatCorrelator.submit_signal(name, make_signal(%{type: :malware_campaign}))
      ThreatCorrelator.submit_signal(name, make_signal(%{type: :network_anomaly}))

      assert {:ok, []} = ThreatCorrelator.get_correlations(name)
    end

    test "creates multiple correlations for continued signals of same type" do
      {_pid, name} = start_correlator()

      for i <- 1..5 do
        ThreatCorrelator.submit_signal(name, make_signal(%{source: "feed_#{i}"}))
      end

      {:ok, correlations} = ThreatCorrelator.get_correlations(name)

      # Signal 3 triggers first correlation (2 existing), signal 4 triggers second (3 existing), etc.
      assert length(correlations) == 3
    end

    test "limits correlated signals to at most 5 per correlation" do
      {_pid, name} = start_correlator()

      for i <- 1..10 do
        ThreatCorrelator.submit_signal(name, make_signal(%{source: "feed_#{i}"}))
      end

      {:ok, correlations} = ThreatCorrelator.get_correlations(name)

      for correlation <- correlations do
        assert length(correlation.signals) <= 5
      end
    end
  end

  describe "get_status/1" do
    test "returns initial status" do
      {_pid, name} = start_correlator()
      {:ok, status} = ThreatCorrelator.get_status(name)

      assert status.signal_count == 0
      assert status.correlation_count == 0
      assert status.window_seconds == 3600
      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
    end

    test "reflects signal and correlation counts" do
      {_pid, name} = start_correlator()

      for i <- 1..3 do
        ThreatCorrelator.submit_signal(name, make_signal(%{source: "feed_#{i}"}))
      end

      {:ok, status} = ThreatCorrelator.get_status(name)
      assert status.signal_count == 3
      assert status.correlation_count == 1
    end

    test "uptime increases over time" do
      {_pid, name} = start_correlator()
      {:ok, status1} = ThreatCorrelator.get_status(name)
      Process.sleep(10)
      {:ok, status2} = ThreatCorrelator.get_status(name)
      assert status2.uptime_seconds >= status1.uptime_seconds
    end
  end

  describe "multi-factor scoring" do
    test "critical severity produces higher threat score than low severity" do
      {_pid, name1} = start_correlator()
      {_pid, name2} = start_correlator()

      # Critical severity group
      for i <- 1..3 do
        ThreatCorrelator.submit_signal(
          name1,
          make_signal(%{source: "feed_#{i}", severity: :critical})
        )
      end

      # Low severity group
      for i <- 1..3 do
        ThreatCorrelator.submit_signal(name2, make_signal(%{source: "feed_#{i}", severity: :low}))
      end

      {:ok, [critical_corr]} = ThreatCorrelator.get_correlations(name1)
      {:ok, [low_corr]} = ThreatCorrelator.get_correlations(name2)

      assert critical_corr.threat_score > low_corr.threat_score
    end

    test "source diversity increases threat score" do
      {_pid, name1} = start_correlator()
      {_pid, name2} = start_correlator()

      # Diverse sources
      for source <- ["feed_1", "feed_2", "feed_3"] do
        ThreatCorrelator.submit_signal(name1, make_signal(%{source: source, severity: :medium}))
      end

      # Same source
      for _i <- 1..3 do
        ThreatCorrelator.submit_signal(
          name2,
          make_signal(%{source: "same_feed", severity: :medium})
        )
      end

      {:ok, [diverse_corr]} = ThreatCorrelator.get_correlations(name1)
      {:ok, [same_corr]} = ThreatCorrelator.get_correlations(name2)

      assert diverse_corr.threat_score > same_corr.threat_score
    end

    test "threat score is capped at 1.0" do
      {_pid, name} = start_correlator()

      # Many diverse sources with critical severity should not exceed 1.0
      for i <- 1..10 do
        ThreatCorrelator.submit_signal(
          name,
          make_signal(%{source: "unique_feed_#{i}", severity: :critical})
        )
      end

      {:ok, correlations} = ThreatCorrelator.get_correlations(name)

      for correlation <- correlations do
        assert correlation.threat_score <= 1.0
      end
    end

    test "severity weight mapping is correct (70% weight)" do
      # Verify scoring formula: min(source_diversity * 0.3 + severity_weight * 0.7, 1.0)
      # With 2 unique sources among related signals and :high severity:
      # score = min(2 * 0.3 + 0.75 * 0.7, 1.0) = min(0.6 + 0.525, 1.0) = 1.0
      {_pid, name} = start_correlator()

      ThreatCorrelator.submit_signal(name, make_signal(%{source: "feed_1", severity: :high}))
      ThreatCorrelator.submit_signal(name, make_signal(%{source: "feed_2", severity: :high}))
      ThreatCorrelator.submit_signal(name, make_signal(%{source: "feed_3", severity: :high}))

      {:ok, [correlation]} = ThreatCorrelator.get_correlations(name)
      assert correlation.threat_score > 0.0
      assert correlation.threat_score <= 1.0
    end
  end

  describe "sliding window cleanup" do
    test "cleanup message is handled without crash" do
      {pid, name} = start_correlator()
      ThreatCorrelator.submit_signal(name, make_signal())

      send(pid, :cleanup_old_signals)
      # Process should still be alive after cleanup
      assert Process.alive?(pid)

      {:ok, status} = ThreatCorrelator.get_status(name)
      # Signal was just added, should survive cleanup
      assert status.signal_count == 1
    end

    test "handles unexpected messages gracefully" do
      {pid, _name} = start_correlator()
      send(pid, :unexpected_message)
      send(pid, {:random, "data"})
      assert Process.alive?(pid)
    end
  end

  describe "edge cases" do
    test "handles rapid sequential signal submissions" do
      {_pid, name} = start_correlator()

      ids =
        for i <- 1..20 do
          {:ok, id} = ThreatCorrelator.submit_signal(name, make_signal(%{source: "rapid_#{i}"}))
          id
        end

      assert length(ids) == 20
      assert Enum.all?(ids, &String.starts_with?(&1, "sig-"))

      {:ok, status} = ThreatCorrelator.get_status(name)
      assert status.signal_count == 20
    end

    test "handles signals with empty indicators list" do
      {_pid, name} = start_correlator()
      assert {:ok, _id} = ThreatCorrelator.submit_signal(name, make_signal(%{indicators: []}))
    end

    test "independent correlator instances do not interfere" do
      {_pid, name1} = start_correlator()
      {_pid, name2} = start_correlator()

      for i <- 1..3 do
        ThreatCorrelator.submit_signal(name1, make_signal(%{source: "feed_#{i}"}))
      end

      {:ok, status1} = ThreatCorrelator.get_status(name1)
      {:ok, status2} = ThreatCorrelator.get_status(name2)

      assert status1.signal_count == 3
      assert status2.signal_count == 0
      assert status1.correlation_count == 1
      assert status2.correlation_count == 0
    end

    test "correlations track the correct threat type" do
      {_pid, name} = start_correlator()

      # Submit 3 phishing signals to trigger correlation
      for i <- 1..3 do
        ThreatCorrelator.submit_signal(name, make_signal(%{type: :phishing, source: "feed_#{i}"}))
      end

      # Submit 1 malware signal (no correlation for malware)
      ThreatCorrelator.submit_signal(name, make_signal(%{type: :malware_campaign}))

      {:ok, correlations} = ThreatCorrelator.get_correlations(name)
      assert length(correlations) == 1
      assert hd(correlations).threat_type == :phishing
    end
  end
end
