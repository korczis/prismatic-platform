defmodule PrismaticIssueIntel.PatternEvolutionTest do
  use ExUnit.Case, async: false

  alias PrismaticIssueIntel.PatternEvolution

  setup do
    PatternEvolution.reset_all()
    :ok
  end

  describe "record_classification/4" do
    test "records a classification with valid confidence" do
      assert {:ok, record} =
               PatternEvolution.record_classification("iss-1", :unsafe_fallback, 0.85)

      assert record.issue_id == "iss-1"
      assert record.pattern == :unsafe_fallback
      assert record.confidence == 0.85
      assert %DateTime{} = record.recorded_at
    end

    test "accepts nil issue_id (dry-run scenarios)" do
      assert {:ok, _} = PatternEvolution.record_classification(nil, :chore, 0.5)
    end

    test "rejects confidence > 1.0 via guard" do
      assert_raise FunctionClauseError, fn ->
        PatternEvolution.record_classification("iss-x", :chore, 1.5)
      end
    end

    test "rejects confidence < 0.0 via guard" do
      assert_raise FunctionClauseError, fn ->
        PatternEvolution.record_classification("iss-x", :chore, -0.1)
      end
    end
  end

  describe "aggregate_patterns/1" do
    test "returns zero-state when no classifications recorded" do
      agg = PatternEvolution.aggregate_patterns(:all)

      assert agg.total == 0
      assert agg.distribution == %{}
      assert agg.window == :all
    end

    test "aggregates :all classifications" do
      PatternEvolution.record_classification("a", :unsafe_fallback, 0.9)
      PatternEvolution.record_classification("b", :unsafe_fallback, 0.85)
      PatternEvolution.record_classification("c", :race_condition, 0.7)

      agg = PatternEvolution.aggregate_patterns(:all)

      assert agg.total == 3
      assert agg.distribution[:unsafe_fallback] == 2
      assert agg.distribution[:race_condition] == 1
    end

    test ":recent window excludes old records" do
      # Old record (older than 30 days)
      old_ts = DateTime.utc_now() |> DateTime.add(-90 * 86_400, :second)
      PatternEvolution.record_classification("old", :chore, 0.5, recorded_at: old_ts)

      # Fresh record
      PatternEvolution.record_classification("new", :unsafe_fallback, 0.9)

      recent = PatternEvolution.aggregate_patterns(:recent)
      assert recent.total == 1
      assert recent.distribution[:unsafe_fallback] == 1
      refute Map.has_key?(recent.distribution, :chore)
    end

    test "{:days, n} custom window" do
      ten_days_ago = DateTime.utc_now() |> DateTime.add(-10 * 86_400, :second)
      PatternEvolution.record_classification("a", :chore, 0.5, recorded_at: ten_days_ago)
      PatternEvolution.record_classification("b", :chore, 0.5)

      assert PatternEvolution.aggregate_patterns({:days, 5}).total == 1
      assert PatternEvolution.aggregate_patterns({:days, 30}).total == 2
    end
  end

  describe "detect_drift/0" do
    test "drifted=false when sample size below minimum" do
      Enum.each(1..3, fn n ->
        PatternEvolution.record_classification("iss-#{n}", :chore, 0.5)
      end)

      assert %{drifted: false, shifts: []} = PatternEvolution.detect_drift()
    end

    test "drifted=false when distributions are stable" do
      # 20 records, all :unsafe_fallback (no drift possible)
      Enum.each(1..20, fn n ->
        PatternEvolution.record_classification("iss-#{n}", :unsafe_fallback, 0.9)
      end)

      result = PatternEvolution.detect_drift()
      refute result.drifted
    end

    test "drifted=true when recent distribution shifts > threshold pp" do
      # 20 old :chore + 5 recent :performance_regression
      old_ts = DateTime.utc_now() |> DateTime.add(-60 * 86_400, :second)

      Enum.each(1..20, fn n ->
        PatternEvolution.record_classification("old-#{n}", :chore, 0.5, recorded_at: old_ts)
      end)

      Enum.each(1..5, fn n ->
        PatternEvolution.record_classification("new-#{n}", :performance_regression, 0.9)
      end)

      result = PatternEvolution.detect_drift()
      assert result.drifted == true
      assert result.sample_size == 25
    end

    test "returns threshold + sample_size metadata" do
      Enum.each(1..15, fn n ->
        PatternEvolution.record_classification("iss-#{n}", :chore, 0.5)
      end)

      result = PatternEvolution.detect_drift()
      assert result.threshold_pct == PatternEvolution.drift_threshold_pct()
      assert result.sample_size >= 15
    end
  end

  describe "suggest_new_patterns/0" do
    test "returns [] when no fallback classifications recorded" do
      assert PatternEvolution.suggest_new_patterns() == []
    end

    test "returns [] when below cluster threshold" do
      # Only 3 :chore classifications with shared keyword (< threshold of 5)
      Enum.each(1..3, fn n ->
        PatternEvolution.record_classification("migration-#{n}", :chore, 0.5)
      end)

      assert PatternEvolution.suggest_new_patterns() == []
    end

    test "suggests new pattern when keyword cluster meets threshold" do
      # 6 :chore classifications all sharing 'migration' keyword
      Enum.each(1..6, fn n ->
        PatternEvolution.record_classification("migration-task-#{n}", :chore, 0.5)
      end)

      suggestions = PatternEvolution.suggest_new_patterns()

      assert length(suggestions) >= 1

      assert Enum.any?(suggestions, fn s ->
               s.suggested_name == "migration" and s.parent_pattern == :chore
             end)
    end
  end

  describe "constants" do
    test "recent_window_days/0 is 30" do
      assert PatternEvolution.recent_window_days() == 30
    end

    test "drift_threshold_pct/0 is 25" do
      assert PatternEvolution.drift_threshold_pct() == 25
    end
  end
end
