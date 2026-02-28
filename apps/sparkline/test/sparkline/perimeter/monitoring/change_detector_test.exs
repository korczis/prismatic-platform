defmodule Sparkline.Perimeter.Monitoring.ChangeDetectorTest do
  use ExUnit.Case, async: true

  alias Sparkline.Perimeter.Monitoring.ChangeDetector

  describe "detect_changes/2" do
    test "detects initial scan when previous state is nil" do
      current_state = build_attack_surface()

      {:ok, changes} = ChangeDetector.detect_changes(nil, current_state)

      assert changes.type == :initial_scan
      assert changes.significance == :high
      assert changes.risk_score == 1.0
      assert changes.summary.new_assets > 0
    end

    test "detects no changes between identical states" do
      state = build_attack_surface()

      {:ok, changes} = ChangeDetector.detect_changes(state, state)

      assert changes.type == :incremental_scan
      assert changes.details.assets.stats.net_change == 0
      assert changes.details.vulnerabilities.stats.net_change == 0
      assert changes.details.exposure.delta == 0
    end

    test "detects new assets" do
      previous = build_attack_surface()

      current =
        Map.update!(previous, :assets, fn assets ->
          assets ++ [%{type: :domain, value: "new.example.com", status: :active}]
        end)

      {:ok, changes} = ChangeDetector.detect_changes(previous, current)

      assert changes.details.assets.stats.total_added == 1
      assert changes.details.assets.stats.total_removed == 0
    end

    test "detects removed assets" do
      previous = build_attack_surface()
      current = Map.update!(previous, :assets, fn [_first | rest] -> rest end)

      {:ok, changes} = ChangeDetector.detect_changes(previous, current)

      assert changes.details.assets.stats.total_removed == 1
      assert changes.details.assets.stats.total_added == 0
    end

    test "detects new vulnerabilities" do
      previous = build_attack_surface()

      current =
        Map.put(previous, :vulnerabilities, [
          %{
            severity: :critical,
            type: :cve,
            identifier: "CVE-2024-1234",
            affected_asset: "api.example.com",
            description: "Critical vulnerability"
          }
        ])

      {:ok, changes} = ChangeDetector.detect_changes(previous, current)

      assert changes.details.vulnerabilities.stats.total_new == 1
      assert changes.significance in [:critical, :high]
    end

    test "detects exposure changes" do
      previous = build_attack_surface(%{exposure_score: 50})
      current = Map.put(previous, :exposure_score, 80)

      {:ok, changes} = ChangeDetector.detect_changes(previous, current)

      assert changes.details.exposure.delta == 30
      assert changes.details.exposure.trend == :increasing
      assert changes.details.exposure.severity == :critical
    end

    test "detects network port changes" do
      previous = build_attack_surface()
      current = put_in(previous, [:metadata, :open_ports], [22, 80, 443, 3306])

      {:ok, changes} = ChangeDetector.detect_changes(previous, current)

      assert 3306 in changes.details.network.new_ports
      assert 3306 in changes.details.network.high_risk_ports
    end
  end

  describe "analyze_change_patterns/1" do
    test "analyzes trends from change history" do
      history = [
        %{risk_score: 0.3, timestamp: DateTime.utc_now()},
        %{risk_score: 0.4, timestamp: DateTime.utc_now()},
        %{risk_score: 0.5, timestamp: DateTime.utc_now()},
        %{risk_score: 0.6, timestamp: DateTime.utc_now()},
        %{risk_score: 0.7, timestamp: DateTime.utc_now()}
      ]

      analysis = ChangeDetector.analyze_change_patterns(history)

      assert analysis.trend == :deteriorating
      assert is_float(analysis.velocity)
      assert is_map(analysis.patterns)
    end

    test "returns insufficient data for small history" do
      history = [%{risk_score: 0.5}]

      analysis = ChangeDetector.analyze_change_patterns(history)

      assert analysis.trend == :insufficient_data
    end

    test "detects stable trend" do
      history = [
        %{risk_score: 0.5, timestamp: DateTime.utc_now()},
        %{risk_score: 0.51, timestamp: DateTime.utc_now()},
        %{risk_score: 0.49, timestamp: DateTime.utc_now()},
        %{risk_score: 0.5, timestamp: DateTime.utc_now()}
      ]

      analysis = ChangeDetector.analyze_change_patterns(history)

      assert analysis.trend == :stable
    end

    test "identifies anomalies in history" do
      normal_score = 0.3

      history =
        Enum.map(1..10, fn i ->
          score = if i == 5, do: 0.9, else: normal_score

          %{
            risk_score: score,
            timestamp: DateTime.add(DateTime.utc_now(), i * 3600, :second),
            summary: %{}
          }
        end)

      analysis = ChangeDetector.analyze_change_patterns(history)

      assert length(analysis.anomalies) > 0
      assert hd(analysis.anomalies).risk_score == 0.9
    end
  end

  describe "score_change/1" do
    test "scores critical changes highest" do
      critical_change = %{significance: :critical, timestamp: DateTime.utc_now()}
      high_change = %{significance: :high, timestamp: DateTime.utc_now()}
      medium_change = %{significance: :medium, timestamp: DateTime.utc_now()}

      assert ChangeDetector.score_change(critical_change) >
               ChangeDetector.score_change(high_change)

      assert ChangeDetector.score_change(high_change) >
               ChangeDetector.score_change(medium_change)
    end

    test "applies temporal decay to old changes" do
      recent_change = %{significance: :high, timestamp: DateTime.utc_now()}

      old_change = %{
        significance: :high,
        timestamp: DateTime.add(DateTime.utc_now(), -7 * 24 * 3600, :second)
      }

      assert ChangeDetector.score_change(recent_change) >
               ChangeDetector.score_change(old_change)
    end
  end

  # Helper functions

  defp build_attack_surface(overrides \\ %{}) do
    Map.merge(
      %{
        perimeter_id: "test-perimeter",
        timestamp: DateTime.utc_now(),
        assets: [
          %{type: :domain, value: "example.com", status: :active},
          %{type: :ip, value: "192.168.1.1", status: :active}
        ],
        vulnerabilities: [],
        exposure_score: 50,
        risk_score: 50,
        metadata: %{
          scan_duration: 1000,
          total_endpoints: 100,
          open_ports: [22, 80, 443]
        }
      },
      overrides
    )
  end
end
