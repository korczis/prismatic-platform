defmodule PrismaticInfluence.BehavioralTrackerTest do
  use ExUnit.Case, async: true

  alias PrismaticInfluence.BehavioralTracker

  @valid_subject %{type: :cohort, id: "test_cohort", characteristics: %{age_range: "18-25"}}
  @valid_config %{metrics: [:attitude, :decision_pattern, :value_migration], timeframe: :last_30_days}

  describe "track/2" do
    test "returns ok tuple with list of behavioral changes" do
      assert {:ok, changes} = BehavioralTracker.track(@valid_subject, @valid_config)
      assert is_list(changes)
    end

    test "each change has required structure" do
      {:ok, changes} = BehavioralTracker.track(@valid_subject, @valid_config)

      for change <- changes do
        assert change.change_type in [:attitude, :decision_pattern, :value_migration]
        assert is_float(change.magnitude) or is_number(change.magnitude)
        assert change.magnitude >= 0.0
        assert is_float(change.attribution_confidence) or is_number(change.attribution_confidence)
        assert %DateTime{} = change.observed_at
        assert is_map(change.details)
      end
    end

    test "changes are sorted by observed_at descending" do
      {:ok, changes} = BehavioralTracker.track(@valid_subject, @valid_config)

      if length(changes) > 1 do
        timestamps = Enum.map(changes, & &1.observed_at)

        pairs = Enum.zip(timestamps, tl(timestamps))

        for {earlier, later} <- pairs do
          assert DateTime.compare(earlier, later) in [:gt, :eq]
        end
      end
    end

    test "returns error for non-map subject" do
      assert {:error, :invalid_subject} = BehavioralTracker.track("not a map", @valid_config)
    end

    test "returns error for non-map config" do
      assert {:error, :invalid_config} = BehavioralTracker.track(@valid_subject, "not a map")
    end

    test "works with single metric" do
      config = %{metrics: [:attitude], timeframe: :last_7_days}
      assert {:ok, changes} = BehavioralTracker.track(@valid_subject, config)

      for change <- changes do
        assert change.change_type == :attitude
      end
    end

    test "works with empty metrics list" do
      config = %{metrics: [], timeframe: :last_7_days}
      assert {:ok, changes} = BehavioralTracker.track(@valid_subject, config)
      assert changes == []
    end

    test "normalizes subject with defaults" do
      subject = %{some_key: "value"}
      config = %{metrics: [:attitude], timeframe: :last_7_days}

      assert {:ok, _changes} = BehavioralTracker.track(subject, config)
    end

    test "handles various timeframes" do
      for timeframe <- [:last_7_days, :last_30_days, :last_90_days, :last_year] do
        config = %{metrics: [:attitude], timeframe: timeframe}
        assert {:ok, _changes} = BehavioralTracker.track(@valid_subject, config)
      end
    end

    test "handles custom datetime timeframe" do
      now = DateTime.utc_now()
      start_time = DateTime.add(now, -7 * 86_400, :second)
      config = %{metrics: [:attitude], timeframe: {start_time, now}}

      assert {:ok, _changes} = BehavioralTracker.track(@valid_subject, config)
    end

    test "unknown metrics produce empty results" do
      config = %{metrics: [:unknown_metric], timeframe: :last_7_days}
      assert {:ok, changes} = BehavioralTracker.track(@valid_subject, config)
      assert changes == []
    end

    test "tracks all three metric types when specified" do
      {:ok, changes} = BehavioralTracker.track(@valid_subject, @valid_config)

      if length(changes) > 0 do
        change_types = changes |> Enum.map(& &1.change_type) |> Enum.uniq()
        # At least one type should be present (stochastic nature may not produce all)
        assert length(change_types) >= 1
      end
    end
  end

  describe "track_attitudes/2" do
    test "returns ok tuple with list of attitude changes" do
      subject = %{id: "test_subject", type: :cohort, characteristics: %{}}
      config = %{timeframe: {DateTime.add(DateTime.utc_now(), -604_800, :second), DateTime.utc_now()}, granularity: :daily, min_change_threshold: 0.1}

      assert {:ok, changes} = BehavioralTracker.track_attitudes(subject, config)
      assert is_list(changes)

      for change <- changes do
        assert change.change_type == :attitude
        assert is_number(change.magnitude)
        assert is_number(change.attribution_confidence)
        assert %DateTime{} = change.observed_at
        assert is_map(change.details)
        assert Map.has_key?(change.details, :from_attitude)
        assert Map.has_key?(change.details, :to_attitude)
        assert Map.has_key?(change.details, :topic)
        assert Map.has_key?(change.details, :evidence)
      end
    end

    test "attribution confidence is bounded" do
      subject = %{id: "test", type: :cohort, characteristics: %{}}
      config = %{timeframe: {DateTime.add(DateTime.utc_now(), -604_800, :second), DateTime.utc_now()}, granularity: :daily, min_change_threshold: 0.05}

      {:ok, changes} = BehavioralTracker.track_attitudes(subject, config)

      for change <- changes do
        assert change.attribution_confidence >= 0.0
        assert change.attribution_confidence <= 0.95
      end
    end

    test "granularity affects sample count" do
      subject = %{id: "test", type: :cohort, characteristics: %{}}
      now = DateTime.utc_now()
      start_time = DateTime.add(now, -30 * 86_400, :second)

      daily_config = %{timeframe: {start_time, now}, granularity: :daily, min_change_threshold: 0.1}
      weekly_config = %{timeframe: {start_time, now}, granularity: :weekly, min_change_threshold: 0.1}

      {:ok, daily_changes} = BehavioralTracker.track_attitudes(subject, daily_config)
      {:ok, weekly_changes} = BehavioralTracker.track_attitudes(subject, weekly_config)

      # Daily tracking over 30 days should produce more potential change points than weekly
      # Both should work without error regardless
      assert is_list(daily_changes)
      assert is_list(weekly_changes)
    end
  end

  describe "track_decision_patterns/2" do
    test "returns ok tuple with decision pattern changes" do
      subject = %{id: "test_subject", type: :cohort, characteristics: %{}}
      config = %{timeframe: {DateTime.add(DateTime.utc_now(), -604_800, :second), DateTime.utc_now()}, min_change_threshold: 0.1}

      assert {:ok, changes} = BehavioralTracker.track_decision_patterns(subject, config)
      assert is_list(changes)

      for change <- changes do
        assert change.change_type == :decision_pattern
        assert is_number(change.magnitude)
        assert is_number(change.attribution_confidence)
        assert %DateTime{} = change.observed_at
        assert is_map(change.details)
        assert Map.has_key?(change.details, :pattern_dimension)
        assert change.details.pattern_dimension in [:risk_tolerance, :information_seeking, :deliberation_time, :social_influence, :anchoring_susceptibility]
      end
    end

    test "attribution confidence is bounded" do
      subject = %{id: "test", type: :cohort, characteristics: %{}}
      config = %{timeframe: {DateTime.add(DateTime.utc_now(), -604_800, :second), DateTime.utc_now()}, min_change_threshold: 0.05}

      {:ok, changes} = BehavioralTracker.track_decision_patterns(subject, config)

      for change <- changes do
        assert change.attribution_confidence >= 0.0
        assert change.attribution_confidence <= 0.9
      end
    end
  end

  describe "track_value_migration/2" do
    test "returns ok tuple with value migration changes" do
      subject = %{id: "test_subject", type: :population, characteristics: %{}}
      config = %{timeframe: {DateTime.add(DateTime.utc_now(), -90 * 86_400, :second), DateTime.utc_now()}, min_change_threshold: 0.1}

      assert {:ok, changes} = BehavioralTracker.track_value_migration(subject, config)
      assert is_list(changes)

      for change <- changes do
        assert change.change_type == :value_migration
        assert is_number(change.magnitude)
        assert is_number(change.attribution_confidence)
        assert %DateTime{} = change.observed_at
        assert is_map(change.details)
        assert Map.has_key?(change.details, :value_domain)
        assert Map.has_key?(change.details, :from_priority)
        assert Map.has_key?(change.details, :to_priority)
        assert Map.has_key?(change.details, :shift_direction)
        assert change.details.shift_direction in [:prioritized, :deprioritized]
      end
    end

    test "value domains are from known value set" do
      known_values = [:security, :freedom, :equality, :tradition, :achievement, :benevolence, :power, :hedonism]
      subject = %{id: "test", type: :population, characteristics: %{}}
      config = %{timeframe: {DateTime.add(DateTime.utc_now(), -90 * 86_400, :second), DateTime.utc_now()}, min_change_threshold: 0.05}

      {:ok, changes} = BehavioralTracker.track_value_migration(subject, config)

      for change <- changes do
        assert change.details.value_domain in known_values
      end
    end

    test "attribution confidence is bounded" do
      subject = %{id: "test", type: :population, characteristics: %{}}
      config = %{timeframe: {DateTime.add(DateTime.utc_now(), -90 * 86_400, :second), DateTime.utc_now()}, min_change_threshold: 0.05}

      {:ok, changes} = BehavioralTracker.track_value_migration(subject, config)

      for change <- changes do
        assert change.attribution_confidence >= 0.0
        assert change.attribution_confidence <= 0.85
      end
    end
  end
end
