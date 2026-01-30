defmodule PrismaticInfluence.EffectivenessTest do
  use ExUnit.Case, async: true

  alias PrismaticInfluence.Effectiveness

  @valid_comm %{message: "Important message", channel: :broadcast, audience: :general}
  @valid_outcomes %{
    actions: [%{type: :signup}],
    behaviors: [%{type: :engagement, attributed_influence: 0.5}],
    surveys: [%{emotional_response: 0.7, comprehension: 0.8, value_alignment: 0.6}]
  }

  describe "analyze/2" do
    test "returns ok tuple with complete effectiveness report" do
      assert {:ok, report} = Effectiveness.analyze(@valid_comm, @valid_outcomes)
      assert is_float(report.resonance_score)
      assert is_float(report.action_correlation)
      assert is_float(report.behavioral_attribution)
      assert is_float(report.confidence)
      assert %DateTime{} = report.analysis_timestamp
      assert is_map(report.breakdown)
    end

    test "resonance score is between 0 and 1" do
      {:ok, report} = Effectiveness.analyze(@valid_comm, @valid_outcomes)
      assert report.resonance_score >= 0.0 and report.resonance_score <= 1.0
    end

    test "action correlation is between 0 and 1" do
      {:ok, report} = Effectiveness.analyze(@valid_comm, @valid_outcomes)
      assert report.action_correlation >= 0.0 and report.action_correlation <= 1.0
    end

    test "behavioral attribution is between 0 and 1" do
      {:ok, report} = Effectiveness.analyze(@valid_comm, @valid_outcomes)
      assert report.behavioral_attribution >= 0.0 and report.behavioral_attribution <= 1.0
    end

    test "confidence is between 0 and 1" do
      {:ok, report} = Effectiveness.analyze(@valid_comm, @valid_outcomes)
      assert report.confidence >= 0.0 and report.confidence <= 1.0
    end

    test "breakdown contains resonance, correlation, and attribution details" do
      {:ok, report} = Effectiveness.analyze(@valid_comm, @valid_outcomes)
      assert Map.has_key?(report.breakdown, :resonance)
      assert Map.has_key?(report.breakdown, :correlation)
      assert Map.has_key?(report.breakdown, :attribution)
    end

    test "returns error for non-map communication" do
      assert {:error, :invalid_communication} = Effectiveness.analyze("not a map", @valid_outcomes)
    end

    test "returns error for non-map outcomes" do
      assert {:error, :invalid_outcomes} = Effectiveness.analyze(@valid_comm, "not a map")
    end

    test "works with empty outcomes" do
      assert {:ok, report} = Effectiveness.analyze(@valid_comm, %{})
      assert is_float(report.resonance_score)
    end

    test "works with minimal communication" do
      assert {:ok, report} = Effectiveness.analyze(%{}, %{})
      assert is_float(report.resonance_score)
    end
  end

  describe "analyze_resonance/2" do
    test "returns ok tuple with resonance data" do
      comm = %{message: "test", channel: :broadcast, audience: :general, timestamp: DateTime.utc_now(), metadata: %{}, id: "test_id"}
      outcomes = %{surveys: [%{emotional_response: 0.7, comprehension: 0.8, value_alignment: 0.6}], actions: [], behaviors: [], metadata: %{}, timeframe: :post_communication}

      assert {:ok, resonance} = Effectiveness.analyze_resonance(comm, outcomes)
      assert is_float(resonance.score)
      assert resonance.score >= 0.0 and resonance.score <= 1.0
      assert is_number(resonance.emotional)
      assert is_number(resonance.cognitive)
      assert is_number(resonance.value_alignment)
      assert resonance.resonance_type in [:strong, :moderate, :weak, :minimal]
    end

    test "resonance score reflects survey data" do
      comm = %{message: "test", channel: :broadcast, audience: :general, timestamp: DateTime.utc_now(), metadata: %{}, id: "id1"}

      high_outcomes = %{surveys: [%{emotional_response: 0.9, comprehension: 0.9, value_alignment: 0.9}], actions: [], behaviors: [], metadata: %{}, timeframe: :post_communication}
      low_outcomes = %{surveys: [%{emotional_response: 0.1, comprehension: 0.1, value_alignment: 0.1}], actions: [], behaviors: [], metadata: %{}, timeframe: :post_communication}

      {:ok, high_resonance} = Effectiveness.analyze_resonance(comm, high_outcomes)
      {:ok, low_resonance} = Effectiveness.analyze_resonance(comm, low_outcomes)

      assert high_resonance.score > low_resonance.score
    end

    test "defaults to 0.5 when no surveys present" do
      comm = %{message: "test", channel: :broadcast, audience: :general, timestamp: DateTime.utc_now(), metadata: %{}, id: "id1"}
      outcomes = %{surveys: [], actions: [], behaviors: [], metadata: %{}, timeframe: :post_communication}

      {:ok, resonance} = Effectiveness.analyze_resonance(comm, outcomes)
      assert_in_delta resonance.score, 0.5, 0.01
    end

    test "confidence increases with larger sample sizes" do
      comm = %{message: "test", channel: :broadcast, audience: :general, timestamp: DateTime.utc_now(), metadata: %{}, id: "id1"}

      small_outcomes = %{
        surveys: [%{emotional_response: 0.5}],
        actions: [],
        behaviors: [],
        metadata: %{},
        timeframe: :post_communication
      }

      large_outcomes = %{
        surveys: Enum.map(1..100, fn _ -> %{emotional_response: 0.5} end),
        actions: Enum.map(1..50, fn _ -> %{type: :click} end),
        behaviors: [],
        metadata: %{},
        timeframe: :post_communication
      }

      {:ok, small_res} = Effectiveness.analyze_resonance(comm, small_outcomes)
      {:ok, large_res} = Effectiveness.analyze_resonance(comm, large_outcomes)

      assert large_res.confidence > small_res.confidence
    end
  end

  describe "correlate_actions/2" do
    test "returns ok tuple with correlation data for actions present" do
      comm = %{message: "test", channel: :broadcast, audience: :general, timestamp: DateTime.utc_now(), metadata: %{}, id: "id1"}
      outcomes = %{actions: [%{type: :click}, %{type: :share}], behaviors: [], surveys: [], metadata: %{}, timeframe: :post_communication}

      assert {:ok, correlation} = Effectiveness.correlate_actions(comm, outcomes)
      assert is_float(correlation.coefficient)
      assert is_float(correlation.confidence)
      assert correlation.correlation_type in [:strong, :moderate, :weak, :negligible]
      assert correlation.sample_size == 2
    end

    test "returns insufficient data for empty actions" do
      comm = %{message: "test", channel: :broadcast, audience: :general, timestamp: DateTime.utc_now(), metadata: %{}, id: "id1"}
      outcomes = %{actions: [], behaviors: [], surveys: [], metadata: %{}, timeframe: :post_communication}

      {:ok, correlation} = Effectiveness.correlate_actions(comm, outcomes)
      assert correlation.coefficient == 0.0
      assert correlation.confidence == 0.1
      assert correlation.correlation_type == :insufficient_data
      assert correlation.sample_size == 0
    end

    test "confidence increases with more actions" do
      comm = %{message: "test", channel: :broadcast, audience: :general, timestamp: DateTime.utc_now(), metadata: %{}, id: "id1"}

      few_actions = %{actions: Enum.map(1..5, fn _ -> %{type: :click} end), behaviors: [], surveys: [], metadata: %{}, timeframe: :post_communication}
      many_actions = %{actions: Enum.map(1..500, fn _ -> %{type: :click} end), behaviors: [], surveys: [], metadata: %{}, timeframe: :post_communication}

      {:ok, few_result} = Effectiveness.correlate_actions(comm, few_actions)
      {:ok, many_result} = Effectiveness.correlate_actions(comm, many_actions)

      assert many_result.confidence > few_result.confidence
    end
  end

  describe "attribute_behavior/2" do
    test "returns ok tuple with attribution data for behaviors present" do
      comm = %{message: "test", channel: :broadcast, audience: :general, timestamp: DateTime.utc_now(), metadata: %{}, id: "id1"}
      outcomes = %{
        behaviors: [%{type: :change, attributed_influence: 0.6}],
        actions: [], surveys: [], metadata: %{}, timeframe: :post_communication
      }

      assert {:ok, attribution} = Effectiveness.attribute_behavior(comm, outcomes)
      assert is_float(attribution.attribution_score)
      assert attribution.attribution_score >= 0.0 and attribution.attribution_score <= 1.0
      assert is_float(attribution.confidence)
      assert attribution.attribution_method == :multi_method
      assert attribution.sample_size == 1
    end

    test "returns insufficient data for empty behaviors" do
      comm = %{message: "test", channel: :broadcast, audience: :general, timestamp: DateTime.utc_now(), metadata: %{}, id: "id1"}
      outcomes = %{behaviors: [], actions: [], surveys: [], metadata: %{}, timeframe: :post_communication}

      {:ok, attribution} = Effectiveness.attribute_behavior(comm, outcomes)
      assert attribution.attribution_score == 0.0
      assert attribution.confidence == 0.1
      assert attribution.attribution_method == :insufficient_data
      assert attribution.sample_size == 0
    end

    test "confound adjustment reduces attribution score" do
      comm = %{message: "test", channel: :broadcast, audience: :general, timestamp: DateTime.utc_now(), metadata: %{}, id: "id1"}

      no_confounds = %{
        behaviors: [%{attributed_influence: 0.8}],
        actions: [], surveys: [],
        metadata: %{},
        timeframe: :post_communication
      }

      with_confounds = %{
        behaviors: [%{attributed_influence: 0.8}],
        actions: [], surveys: [],
        metadata: %{known_confounds: [:weather, :economics, :media_event, :season, :holiday]},
        timeframe: :post_communication
      }

      {:ok, clean_result} = Effectiveness.attribute_behavior(comm, no_confounds)
      {:ok, confounded_result} = Effectiveness.attribute_behavior(comm, with_confounds)

      assert clean_result.attribution_score >= confounded_result.attribution_score
    end

    test "control group and baseline increase confidence" do
      comm = %{message: "test", channel: :broadcast, audience: :general, timestamp: DateTime.utc_now(), metadata: %{}, id: "id1"}

      basic = %{
        behaviors: Enum.map(1..50, fn _ -> %{attributed_influence: 0.5} end),
        actions: [], surveys: [], metadata: %{}, timeframe: :post_communication
      }

      with_controls = %{
        behaviors: Enum.map(1..50, fn _ -> %{attributed_influence: 0.5} end),
        actions: [], surveys: [], metadata: %{}, timeframe: :post_communication,
        control_group: true,
        baseline: %{prior_behavior: 0.3}
      }

      {:ok, basic_result} = Effectiveness.attribute_behavior(comm, basic)
      {:ok, control_result} = Effectiveness.attribute_behavior(comm, with_controls)

      assert control_result.confidence > basic_result.confidence
    end
  end
end
