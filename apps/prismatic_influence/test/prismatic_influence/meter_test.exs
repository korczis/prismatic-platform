defmodule PrismaticInfluence.MeterTest do
  use ExUnit.Case, async: true

  alias PrismaticInfluence.Meter

  @valid_subject %{type: :narrative, content: "Test narrative content"}
  @valid_context %{audience: :general_public, timeframe: :last_7_days}

  describe "measure/2" do
    test "returns ok tuple with complete influence metrics" do
      assert {:ok, metrics} = Meter.measure(@valid_subject, @valid_context)
      assert is_integer(metrics.reach)
      assert metrics.reach >= 0
      assert is_float(metrics.engagement)
      assert is_float(metrics.penetration_depth)
      assert is_float(metrics.temporal_persistence)
      assert is_float(metrics.confidence)
      assert %DateTime{} = metrics.measured_at
      assert is_map(metrics.metadata)
    end

    test "includes reach details in metadata" do
      assert {:ok, metrics} = Meter.measure(@valid_subject, @valid_context)
      reach_details = metrics.metadata.reach_details

      assert Map.has_key?(reach_details, :value)
      assert Map.has_key?(reach_details, :base_reach)
      assert Map.has_key?(reach_details, :amplification_factor)
      assert Map.has_key?(reach_details, :organic_spread)
      assert Map.has_key?(reach_details, :confidence)
      assert Map.has_key?(reach_details, :breakdown)
    end

    test "includes engagement details in metadata" do
      assert {:ok, metrics} = Meter.measure(@valid_subject, @valid_context)
      engagement_details = metrics.metadata.engagement_details

      assert Map.has_key?(engagement_details, :score)
      assert Map.has_key?(engagement_details, :interaction_depth)
      assert Map.has_key?(engagement_details, :time_engagement)
      assert Map.has_key?(engagement_details, :action_rate)
      assert Map.has_key?(engagement_details, :engagement_type)
    end

    test "includes penetration details in metadata" do
      assert {:ok, metrics} = Meter.measure(@valid_subject, @valid_context)
      penetration_details = metrics.metadata.penetration_details

      assert Map.has_key?(penetration_details, :depth)
      assert Map.has_key?(penetration_details, :cognitive)
      assert Map.has_key?(penetration_details, :behavioral)
      assert Map.has_key?(penetration_details, :attitudinal)
      assert Map.has_key?(penetration_details, :penetration_level)
    end

    test "includes persistence details in metadata" do
      assert {:ok, metrics} = Meter.measure(@valid_subject, @valid_context)
      persistence_details = metrics.metadata.persistence_details

      assert Map.has_key?(persistence_details, :duration_factor)
      assert Map.has_key?(persistence_details, :decay_rate)
      assert Map.has_key?(persistence_details, :reinforcement_factor)
      assert Map.has_key?(persistence_details, :estimated_half_life_days)
      assert Map.has_key?(persistence_details, :persistence_class)
    end

    test "engagement score is between 0 and 1" do
      assert {:ok, metrics} = Meter.measure(@valid_subject, @valid_context)
      assert metrics.engagement >= 0.0 and metrics.engagement <= 1.0
    end

    test "penetration depth is between 0 and 1" do
      assert {:ok, metrics} = Meter.measure(@valid_subject, @valid_context)
      assert metrics.penetration_depth >= 0.0 and metrics.penetration_depth <= 1.0
    end

    test "temporal persistence is between 0 and 1" do
      assert {:ok, metrics} = Meter.measure(@valid_subject, @valid_context)
      assert metrics.temporal_persistence >= 0.0 and metrics.temporal_persistence <= 1.0
    end

    test "returns error for non-map subject" do
      assert {:error, :invalid_subject_format} = Meter.measure("not a map", @valid_context)
    end

    test "returns error for non-map context" do
      assert {:error, :invalid_context_format} = Meter.measure(@valid_subject, "not a map")
    end

    test "works with minimal subject" do
      assert {:ok, _metrics} = Meter.measure(%{}, @valid_context)
    end

    test "works with minimal context" do
      assert {:ok, _metrics} = Meter.measure(@valid_subject, %{})
    end

    test "works with various timeframes" do
      for timeframe <- [:last_24_hours, :last_7_days, :last_30_days, :last_90_days] do
        assert {:ok, _metrics} = Meter.measure(@valid_subject, %{timeframe: timeframe})
      end
    end

    test "works with custom datetime timeframe" do
      now = DateTime.utc_now()
      start_time = DateTime.add(now, -86_400, :second)
      context = %{timeframe: {start_time, now}}

      assert {:ok, _metrics} = Meter.measure(@valid_subject, context)
    end
  end

  describe "calculate_reach/2" do
    test "returns ok tuple with reach data" do
      subject = %{type: :narrative, content: "test", id: "test_id", metadata: %{}}
      context = %{audience: :general_public, channels: [:social_media, :news], timeframe: {DateTime.utc_now(), DateTime.utc_now()}, baseline: nil}

      assert {:ok, reach} = Meter.calculate_reach(subject, context)
      assert is_integer(reach.value)
      assert reach.value >= 0
      assert is_number(reach.base_reach)
      assert is_number(reach.amplification_factor)
      assert is_integer(reach.organic_spread)
      assert is_float(reach.confidence)
      assert is_map(reach.breakdown)
    end

    test "general_public audience produces larger reach than niche" do
      subject = %{type: :narrative, content: "test", id: "id1", metadata: %{}}
      base_context = %{channels: [:all], timeframe: {DateTime.utc_now(), DateTime.utc_now()}, baseline: nil}

      {:ok, general} = Meter.calculate_reach(subject, Map.put(base_context, :audience, :general_public))
      {:ok, niche} = Meter.calculate_reach(subject, Map.put(base_context, :audience, :niche))

      assert general.base_reach > niche.base_reach
    end

    test "reach breakdown includes direct, amplified, and organic" do
      subject = %{type: :narrative, content: "test", id: "id1", metadata: %{}}
      context = %{audience: :targeted, channels: [:all], timeframe: {DateTime.utc_now(), DateTime.utc_now()}, baseline: nil}

      {:ok, reach} = Meter.calculate_reach(subject, context)
      assert Map.has_key?(reach.breakdown, :direct)
      assert Map.has_key?(reach.breakdown, :amplified)
      assert Map.has_key?(reach.breakdown, :organic)
    end

    test "viral content has higher reach factor" do
      base_context = %{audience: :general_public, channels: [:all], timeframe: {DateTime.utc_now(), DateTime.utc_now()}, baseline: nil}
      viral = %{type: :viral, content: "test", id: "v1", metadata: %{}}
      normal = %{type: :narrative, content: "test", id: "n1", metadata: %{}}

      {:ok, viral_reach} = Meter.calculate_reach(viral, base_context)
      {:ok, normal_reach} = Meter.calculate_reach(normal, base_context)

      assert viral_reach.base_reach > normal_reach.base_reach
    end
  end

  describe "analyze_engagement/2" do
    test "returns ok tuple with engagement analysis" do
      subject = %{type: :narrative, content: "test", id: "id1", metadata: %{}}
      context = %{audience: :general_public, channels: [:all], timeframe: {DateTime.utc_now(), DateTime.utc_now()}, baseline: nil}

      assert {:ok, engagement} = Meter.analyze_engagement(subject, context)
      assert is_float(engagement.score)
      assert engagement.score >= 0.0 and engagement.score <= 1.0
      assert is_number(engagement.interaction_depth)
      assert is_number(engagement.time_engagement)
      assert is_number(engagement.action_rate)
      assert engagement.engagement_type in [:deep, :moderate, :shallow, :minimal]
    end
  end

  describe "analyze_penetration/2" do
    test "returns ok tuple with penetration analysis" do
      subject = %{type: :narrative, content: "test", id: "id1", metadata: %{}}
      context = %{audience: :general_public, channels: [:all], timeframe: {DateTime.utc_now(), DateTime.utc_now()}, baseline: nil}

      assert {:ok, penetration} = Meter.analyze_penetration(subject, context)
      assert is_float(penetration.depth)
      assert penetration.depth >= 0.0 and penetration.depth <= 1.0
      assert is_number(penetration.cognitive)
      assert is_number(penetration.behavioral)
      assert is_number(penetration.attitudinal)
      assert penetration.penetration_level in [:deep, :moderate, :surface, :minimal]
    end
  end

  describe "analyze_temporal_persistence/2" do
    test "returns ok tuple with persistence analysis" do
      subject = %{type: :narrative, content: "test", id: "id1", metadata: %{}}
      context = %{audience: :general_public, channels: [:all], timeframe: {DateTime.utc_now(), DateTime.utc_now()}, baseline: nil}

      assert {:ok, persistence} = Meter.analyze_temporal_persistence(subject, context)
      assert is_float(persistence.duration_factor)
      assert persistence.duration_factor >= 0.0 and persistence.duration_factor <= 1.0
      assert is_number(persistence.decay_rate)
      assert is_number(persistence.reinforcement_factor)
      assert is_float(persistence.estimated_half_life_days)
      assert persistence.estimated_half_life_days > 0
      assert persistence.persistence_class in [:permanent, :lasting, :temporary, :ephemeral]
    end
  end
end
