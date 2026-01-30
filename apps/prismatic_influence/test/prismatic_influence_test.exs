defmodule PrismaticInfluenceTest do
  use ExUnit.Case, async: true

  alias PrismaticInfluence

  describe "version/0" do
    test "returns a semantic version string" do
      version = PrismaticInfluence.version()
      assert is_binary(version)
      assert version =~ ~r/^\d+\.\d+\.\d+$/
    end

    test "returns 0.1.0 for current release" do
      assert PrismaticInfluence.version() == "0.1.0"
    end
  end

  describe "measure_influence/2" do
    test "returns ok tuple with metrics for valid subject and context" do
      subject = %{type: :narrative, content: "Climate action is urgent"}
      context = %{audience: :general_public, timeframe: :last_7_days}

      assert {:ok, metrics} = PrismaticInfluence.measure_influence(subject, context)
      assert is_integer(metrics.reach)
      assert metrics.reach >= 0
      assert is_float(metrics.engagement)
      assert metrics.engagement >= 0.0 and metrics.engagement <= 1.0
      assert is_float(metrics.penetration_depth)
      assert is_float(metrics.temporal_persistence)
      assert is_float(metrics.confidence)
      assert %DateTime{} = metrics.measured_at
    end

    test "returns ok tuple with metadata containing details" do
      subject = %{type: :message, content: "Important announcement"}
      context = %{audience: :targeted, timeframe: :last_30_days}

      assert {:ok, metrics} = PrismaticInfluence.measure_influence(subject, context)
      assert is_map(metrics.metadata)
      assert Map.has_key?(metrics.metadata, :reach_details)
      assert Map.has_key?(metrics.metadata, :engagement_details)
      assert Map.has_key?(metrics.metadata, :penetration_details)
      assert Map.has_key?(metrics.metadata, :persistence_details)
    end

    test "rejects optimization intent in context" do
      subject = %{type: :narrative, content: "test"}
      context = %{intent: :optimization}

      assert {:error, {:ethics_violation, :optimization_request_prohibited}} =
               PrismaticInfluence.measure_influence(subject, context)
    end

    test "rejects manipulation intent in context" do
      subject = %{type: :narrative, content: "test"}
      context = %{intent: :manipulation}

      assert {:error, {:ethics_violation, :optimization_request_prohibited}} =
               PrismaticInfluence.measure_influence(subject, context)
    end

    test "rejects prohibited subject types" do
      subject = %{type: :child, content: "test"}
      context = %{audience: :general_public}

      assert {:error, {:ethics_violation, :prohibited_subject_type}} =
               PrismaticInfluence.measure_influence(subject, context)
    end

    test "rejects prohibited purposes" do
      subject = %{type: :narrative, content: "test"}
      context = %{purpose: :coercion}

      assert {:error, {:ethics_violation, :prohibited_purpose}} =
               PrismaticInfluence.measure_influence(subject, context)
    end

    test "works with minimal subject and context maps" do
      assert {:ok, metrics} = PrismaticInfluence.measure_influence(%{}, %{})
      assert is_integer(metrics.reach)
      assert is_float(metrics.engagement)
    end

    test "handles various audience types" do
      subject = %{type: :narrative, content: "test"}

      for audience <- [:general_public, :niche, :targeted, :unknown] do
        assert {:ok, _metrics} =
                 PrismaticInfluence.measure_influence(subject, %{audience: audience})
      end
    end
  end

  describe "detect_discourse_shift/2" do
    test "returns ok tuple with list of shifts for valid data" do
      data = %{source: :social_media, samples: [%{content: "a"}, %{content: "b"}]}
      opts = %{timeframe: :last_30_days, sensitivity: :high}

      assert {:ok, shifts} = PrismaticInfluence.detect_discourse_shift(data, opts)
      assert is_list(shifts)
    end

    test "returns shifts sorted by magnitude descending" do
      samples =
        Enum.map(1..10, fn i ->
          %{content: "sample_#{i}", position: Enum.random([:radical, :acceptable, :sensible])}
        end)

      data = %{source: :media, samples: samples}
      opts = %{sensitivity: :high}

      assert {:ok, shifts} = PrismaticInfluence.detect_discourse_shift(data, opts)

      if length(shifts) > 1 do
        magnitudes = Enum.map(shifts, & &1.magnitude)
        assert magnitudes == Enum.sort(magnitudes, :desc)
      end
    end

    test "rejects non-detection purpose" do
      data = %{purpose: :weaponize, samples: []}

      assert {:error, {:ethics_violation, :non_detection_purpose}} =
               PrismaticInfluence.detect_discourse_shift(data, %{})
    end

    test "works with empty samples" do
      data = %{source: :news, samples: []}
      opts = %{sensitivity: :medium}

      assert {:ok, shifts} = PrismaticInfluence.detect_discourse_shift(data, opts)
      assert is_list(shifts)
    end

    test "works with minimal input maps" do
      assert {:ok, shifts} = PrismaticInfluence.detect_discourse_shift(%{}, %{})
      assert is_list(shifts)
    end
  end

  describe "analyze_effectiveness/2" do
    test "returns ok tuple with effectiveness report for valid input" do
      comm = %{message: "Vote for change", channel: :broadcast}
      outcomes = %{actions: [%{type: :vote}], behaviors: [%{type: :turnout}], surveys: [%{emotional_response: 0.7, comprehension: 0.8, value_alignment: 0.6}]}

      assert {:ok, report} = PrismaticInfluence.analyze_effectiveness(comm, outcomes)
      assert is_float(report.resonance_score)
      assert report.resonance_score >= 0.0 and report.resonance_score <= 1.0
      assert is_float(report.action_correlation)
      assert is_float(report.behavioral_attribution)
      assert is_float(report.confidence)
      assert %DateTime{} = report.analysis_timestamp
      assert is_map(report.breakdown)
    end

    test "rejects invalid analysis purpose" do
      comm = %{analysis_purpose: :profit_maximization}
      outcomes = %{}

      assert {:error, {:ethics_violation, :invalid_analysis_purpose}} =
               PrismaticInfluence.analyze_effectiveness(comm, outcomes)
    end

    test "rejects optimization intent in metadata" do
      comm = %{metadata: %{intent: :optimize_influence}}
      outcomes = %{}

      assert {:error, {:ethics_violation, :optimization_intent_detected}} =
               PrismaticInfluence.analyze_effectiveness(comm, outcomes)
    end

    test "works with empty outcome data" do
      comm = %{message: "test message"}
      outcomes = %{}

      assert {:ok, report} = PrismaticInfluence.analyze_effectiveness(comm, outcomes)
      assert is_float(report.resonance_score)
    end
  end

  describe "track_behavioral_change/2" do
    test "returns ok tuple with list of changes" do
      subject = %{type: :cohort, id: "voters_18_25"}
      config = %{metrics: [:attitude, :decision_pattern], timeframe: :last_90_days}

      assert {:ok, changes} = PrismaticInfluence.track_behavioral_change(subject, config)
      assert is_list(changes)
    end

    test "requires consent for individual tracking" do
      subject = %{type: :individual, id: "person_1", consent_obtained: false}
      config = %{metrics: [:attitude]}

      assert {:error, {:ethics_violation, :individual_tracking_requires_consent}} =
               PrismaticInfluence.track_behavioral_change(subject, config)
    end

    test "allows individual tracking with consent" do
      subject = %{type: :individual, id: "person_1", consent_obtained: true}
      config = %{metrics: [:attitude], timeframe: :last_30_days}

      assert {:ok, changes} = PrismaticInfluence.track_behavioral_change(subject, config)
      assert is_list(changes)
    end

    test "allows population tracking without consent" do
      subject = %{type: :population, id: "general_pop"}
      config = %{metrics: [:attitude], timeframe: :last_7_days}

      assert {:ok, changes} = PrismaticInfluence.track_behavioral_change(subject, config)
      assert is_list(changes)
    end

    test "rejects invalid tracking purpose" do
      subject = %{type: :cohort, id: "test"}
      config = %{purpose: :exploitation}

      assert {:error, {:ethics_violation, :invalid_tracking_purpose, "test"}} =
               PrismaticInfluence.track_behavioral_change(subject, config)
    end
  end

  describe "audit_manipulation/1" do
    test "returns ok tuple with audit result" do
      target = %{campaign_id: "campaign_123", data: [%{content: "test"}]}

      assert {:ok, result} = PrismaticInfluence.audit_manipulation(target)
      assert is_boolean(result.manipulation_detected)
      assert result.severity in [:none, :low, :medium, :high, :critical]
      assert is_list(result.patterns)
      assert is_list(result.recommendations)
      assert %DateTime{} = result.audit_timestamp
      assert is_map(result.details)
    end

    test "returns detailed findings in result" do
      target = %{campaign_id: "test", data: [%{source: :twitter}]}

      assert {:ok, result} = PrismaticInfluence.audit_manipulation(target)
      assert Map.has_key?(result.details, :covert_influence)
      assert Map.has_key?(result.details, :authenticity)
      assert Map.has_key?(result.details, :pattern_matches)
      assert Map.has_key?(result.details, :source_tracing)
    end

    test "rejects invalid audit purpose" do
      target = %{purpose: :blackmail}

      assert {:error, {:ethics_violation, :invalid_audit_purpose}} =
               PrismaticInfluence.audit_manipulation(target)
    end

    test "works with empty data" do
      target = %{data: []}

      assert {:ok, result} = PrismaticInfluence.audit_manipulation(target)
      assert is_boolean(result.manipulation_detected)
    end

    test "works with minimal target" do
      assert {:ok, result} = PrismaticInfluence.audit_manipulation(%{})
      assert result.severity in [:none, :low, :medium, :high, :critical]
    end
  end

  describe "ethics_config/0" do
    test "returns ethics configuration map" do
      config = PrismaticInfluence.ethics_config()
      assert is_map(config)
    end

    test "has optimization feedback disabled" do
      config = PrismaticInfluence.ethics_config()
      assert config.optimization_feedback_enabled == false
    end

    test "is in detection-only mode" do
      config = PrismaticInfluence.ethics_config()
      assert config.mode == :detection_only
    end

    test "requires audit" do
      config = PrismaticInfluence.ethics_config()
      assert config.audit_required == true
    end

    test "prohibits manipulation assistance" do
      config = PrismaticInfluence.ethics_config()
      assert config.manipulation_assistance == :prohibited
    end

    test "has full transparency level" do
      config = PrismaticInfluence.ethics_config()
      assert config.transparency_level == :full
    end
  end
end
