defmodule PrismaticInfluence.EthicsTest do
  use ExUnit.Case, async: true

  alias PrismaticInfluence.Ethics

  describe "current_config/0" do
    test "returns a map with required keys" do
      config = Ethics.current_config()
      assert is_map(config)
      assert Map.has_key?(config, :mode)
      assert Map.has_key?(config, :optimization_feedback_enabled)
      assert Map.has_key?(config, :audit_required)
      assert Map.has_key?(config, :transparency_level)
      assert Map.has_key?(config, :manipulation_assistance)
      assert Map.has_key?(config, :version)
    end

    test "optimization feedback is always disabled" do
      assert Ethics.current_config().optimization_feedback_enabled == false
    end

    test "mode is detection_only" do
      assert Ethics.current_config().mode == :detection_only
    end

    test "version is a string" do
      assert is_binary(Ethics.current_config().version)
    end
  end

  describe "validate_measurement_request/2" do
    test "returns :ok for valid detection request" do
      subject = %{type: :narrative, content: "test"}
      context = %{intent: :detection}

      assert :ok = Ethics.validate_measurement_request(subject, context)
    end

    test "returns :ok for request with no explicit intent" do
      subject = %{type: :narrative}
      context = %{}

      assert :ok = Ethics.validate_measurement_request(subject, context)
    end

    test "rejects optimization intent" do
      subject = %{type: :narrative}
      context = %{intent: :optimization}

      assert {:error, {:ethics_violation, :optimization_request_prohibited}} =
               Ethics.validate_measurement_request(subject, context)
    end

    test "rejects manipulation intent" do
      subject = %{type: :narrative}
      context = %{intent: :manipulation}

      assert {:error, {:ethics_violation, :optimization_request_prohibited}} =
               Ethics.validate_measurement_request(subject, context)
    end

    test "rejects influence_increase intent" do
      subject = %{type: :narrative}
      context = %{intent: :influence_increase}

      assert {:error, {:ethics_violation, :optimization_request_prohibited}} =
               Ethics.validate_measurement_request(subject, context)
    end

    test "rejects prohibited subject type: child" do
      subject = %{type: :child}
      context = %{}

      assert {:error, {:ethics_violation, :prohibited_subject_type}} =
               Ethics.validate_measurement_request(subject, context)
    end

    test "rejects prohibited subject type: minor" do
      subject = %{type: :minor}
      context = %{}

      assert {:error, {:ethics_violation, :prohibited_subject_type}} =
               Ethics.validate_measurement_request(subject, context)
    end

    test "rejects prohibited subject type: vulnerable_person" do
      subject = %{type: :vulnerable_person}
      context = %{}

      assert {:error, {:ethics_violation, :prohibited_subject_type}} =
               Ethics.validate_measurement_request(subject, context)
    end

    test "rejects prohibited purpose: manipulation" do
      subject = %{type: :narrative}
      context = %{purpose: :manipulation}

      assert {:error, {:ethics_violation, :prohibited_purpose}} =
               Ethics.validate_measurement_request(subject, context)
    end

    test "rejects prohibited purpose: coercion" do
      subject = %{type: :narrative}
      context = %{purpose: :coercion}

      assert {:error, {:ethics_violation, :prohibited_purpose}} =
               Ethics.validate_measurement_request(subject, context)
    end

    test "rejects prohibited purpose: exploitation" do
      subject = %{type: :narrative}
      context = %{purpose: :exploitation}

      assert {:error, {:ethics_violation, :prohibited_purpose}} =
               Ethics.validate_measurement_request(subject, context)
    end

    test "allows valid purposes: analysis" do
      subject = %{type: :narrative}
      context = %{purpose: :analysis}

      assert :ok = Ethics.validate_measurement_request(subject, context)
    end
  end

  describe "validate_detection_request/1" do
    test "returns :ok for detection purpose" do
      assert :ok = Ethics.validate_detection_request(%{purpose: :detection})
    end

    test "returns :ok for analysis purpose" do
      assert :ok = Ethics.validate_detection_request(%{purpose: :analysis})
    end

    test "returns :ok when no purpose specified (defaults to detection)" do
      assert :ok = Ethics.validate_detection_request(%{})
    end

    test "rejects non-detection purpose" do
      assert {:error, {:ethics_violation, :non_detection_purpose}} =
               Ethics.validate_detection_request(%{purpose: :weaponize})
    end

    test "rejects optimization purpose" do
      assert {:error, {:ethics_violation, :non_detection_purpose}} =
               Ethics.validate_detection_request(%{purpose: :optimization})
    end
  end

  describe "validate_effectiveness_analysis/1" do
    test "returns :ok for measurement purpose" do
      assert :ok = Ethics.validate_effectiveness_analysis(%{analysis_purpose: :measurement})
    end

    test "returns :ok for detection purpose" do
      assert :ok = Ethics.validate_effectiveness_analysis(%{analysis_purpose: :detection})
    end

    test "returns :ok for transparency purpose" do
      assert :ok = Ethics.validate_effectiveness_analysis(%{analysis_purpose: :transparency})
    end

    test "returns :ok for research purpose" do
      assert :ok = Ethics.validate_effectiveness_analysis(%{analysis_purpose: :research})
    end

    test "returns :ok when no purpose specified (defaults to measurement)" do
      assert :ok = Ethics.validate_effectiveness_analysis(%{})
    end

    test "rejects invalid analysis purpose" do
      assert {:error, {:ethics_violation, :invalid_analysis_purpose}} =
               Ethics.validate_effectiveness_analysis(%{analysis_purpose: :profit})
    end

    test "rejects optimization intent in metadata" do
      comm = %{metadata: %{intent: :optimize_influence}}

      assert {:error, {:ethics_violation, :optimization_intent_detected}} =
               Ethics.validate_effectiveness_analysis(comm)
    end

    test "rejects increase_manipulation intent" do
      comm = %{metadata: %{intent: :increase_manipulation}}

      assert {:error, {:ethics_violation, :optimization_intent_detected}} =
               Ethics.validate_effectiveness_analysis(comm)
    end

    test "rejects improve_persuasion intent" do
      comm = %{metadata: %{intent: :improve_persuasion}}

      assert {:error, {:ethics_violation, :optimization_intent_detected}} =
               Ethics.validate_effectiveness_analysis(comm)
    end
  end

  describe "validate_tracking_request/2" do
    test "returns :ok for monitoring purpose" do
      subject = %{type: :cohort, id: "test"}
      config = %{purpose: :monitoring}

      assert :ok = Ethics.validate_tracking_request(subject, config)
    end

    test "returns :ok for detection purpose" do
      subject = %{type: :cohort, id: "test"}
      config = %{purpose: :detection}

      assert :ok = Ethics.validate_tracking_request(subject, config)
    end

    test "returns :ok for research purpose" do
      subject = %{type: :population, id: "test"}
      config = %{purpose: :research}

      assert :ok = Ethics.validate_tracking_request(subject, config)
    end

    test "returns :ok for transparency purpose" do
      subject = %{type: :population, id: "test"}
      config = %{purpose: :transparency}

      assert :ok = Ethics.validate_tracking_request(subject, config)
    end

    test "rejects invalid tracking purpose" do
      subject = %{type: :cohort, id: "group_a"}
      config = %{purpose: :exploitation}

      assert {:error, {:ethics_violation, :invalid_tracking_purpose, "group_a"}} =
               Ethics.validate_tracking_request(subject, config)
    end

    test "requires consent for individual tracking" do
      subject = %{type: :individual, id: "person_1", consent_obtained: false}
      config = %{purpose: :monitoring}

      assert {:error, {:ethics_violation, :individual_tracking_requires_consent}} =
               Ethics.validate_tracking_request(subject, config)
    end

    test "allows individual tracking with consent" do
      subject = %{type: :individual, id: "person_1", consent_obtained: true}
      config = %{purpose: :monitoring}

      assert :ok = Ethics.validate_tracking_request(subject, config)
    end

    test "allows cohort tracking without consent" do
      subject = %{type: :cohort, id: "cohort_1"}
      config = %{purpose: :monitoring}

      assert :ok = Ethics.validate_tracking_request(subject, config)
    end

    test "allows population tracking without consent" do
      subject = %{type: :population, id: "pop_1"}
      config = %{purpose: :monitoring}

      assert :ok = Ethics.validate_tracking_request(subject, config)
    end
  end

  describe "validate_audit_request/1" do
    test "returns :ok for detection purpose" do
      assert :ok = Ethics.validate_audit_request(%{purpose: :detection})
    end

    test "returns :ok for transparency purpose" do
      assert :ok = Ethics.validate_audit_request(%{purpose: :transparency})
    end

    test "returns :ok for accountability purpose" do
      assert :ok = Ethics.validate_audit_request(%{purpose: :accountability})
    end

    test "returns :ok for forensics purpose" do
      assert :ok = Ethics.validate_audit_request(%{purpose: :forensics})
    end

    test "returns :ok when no purpose specified (defaults to detection)" do
      assert :ok = Ethics.validate_audit_request(%{})
    end

    test "rejects invalid audit purpose" do
      assert {:error, {:ethics_violation, :invalid_audit_purpose}} =
               Ethics.validate_audit_request(%{purpose: :blackmail})
    end
  end

  describe "would_enable_optimization?/1" do
    test "returns true when recommendations contain optimization language about influence" do
      response = %{recommendations: ["improve influence by targeting specific demographics"]}
      assert Ethics.would_enable_optimization?(response)
    end

    test "returns true for maximize influence" do
      response = %{recommendations: ["maximize influence through repetition"]}
      assert Ethics.would_enable_optimization?(response)
    end

    test "returns true for optimize influence" do
      response = %{recommendations: ["optimize influence campaigns"]}
      assert Ethics.would_enable_optimization?(response)
    end

    test "returns true for boost influence" do
      response = %{recommendations: ["boost influence metrics"]}
      assert Ethics.would_enable_optimization?(response)
    end

    test "returns true for enhance influence" do
      response = %{recommendations: ["enhance influence effectiveness"]}
      assert Ethics.would_enable_optimization?(response)
    end

    test "returns true for amplify influence" do
      response = %{recommendations: ["amplify influence reach"]}
      assert Ethics.would_enable_optimization?(response)
    end

    test "returns true for strengthen influence" do
      response = %{recommendations: ["strengthen influence patterns"]}
      assert Ethics.would_enable_optimization?(response)
    end

    test "returns false when no optimization language present" do
      response = %{recommendations: ["monitor discourse patterns", "track changes"]}
      refute Ethics.would_enable_optimization?(response)
    end

    test "returns false for empty recommendations" do
      response = %{recommendations: []}
      refute Ethics.would_enable_optimization?(response)
    end

    test "returns false when missing recommendations key" do
      response = %{}
      refute Ethics.would_enable_optimization?(response)
    end

    test "returns false when keyword present without influence context" do
      response = %{recommendations: ["improve code quality"]}
      refute Ethics.would_enable_optimization?(response)
    end
  end

  describe "sanitize_response/1" do
    test "adds ethics disclaimer to response" do
      response = %{data: "test"}
      sanitized = Ethics.sanitize_response(response)

      assert Map.has_key?(sanitized, :ethics_disclaimer)
      assert is_binary(sanitized.ethics_disclaimer)
      assert sanitized.ethics_disclaimer =~ "detection"
      assert sanitized.ethics_disclaimer =~ "transparency"
    end

    test "removes optimization recommendations" do
      response = %{
        recommendations: [
          "increase influence by targeting youth",
          "monitor discourse patterns",
          "boost effectiveness of campaigns"
        ]
      }

      sanitized = Ethics.sanitize_response(response)
      remaining = sanitized.recommendations

      assert "monitor discourse patterns" in remaining
      refute Enum.any?(remaining, &String.contains?(&1, "increase influence"))
      refute Enum.any?(remaining, &String.contains?(&1, "boost effectiveness"))
    end

    test "preserves non-optimization recommendations" do
      response = %{
        recommendations: [
          "flag content for review",
          "document detected patterns",
          "continue standard monitoring"
        ]
      }

      sanitized = Ethics.sanitize_response(response)
      assert length(sanitized.recommendations) == 3
    end

    test "handles response with no recommendations" do
      response = %{data: "test"}
      sanitized = Ethics.sanitize_response(response)

      assert sanitized.recommendations == []
      assert Map.has_key?(sanitized, :ethics_disclaimer)
    end
  end

  describe "compliance_report/2" do
    test "returns a well-structured compliance report" do
      report = Ethics.compliance_report(:measurement, %{subject: "test"})

      assert report.operation == :measurement
      assert %DateTime{} = report.timestamp
      assert is_map(report.ethics_config)
      assert report.compliance_status == :compliant
      assert report.optimization_feedback_blocked == true
      assert report.audit_logged == true
      assert is_map(report.data_summary)
    end

    test "includes data summary with keys present" do
      data = %{a: 1, b: 2, c: 3}
      report = Ethics.compliance_report(:audit, data)

      assert :a in report.data_summary.keys_present
      assert :b in report.data_summary.keys_present
      assert :c in report.data_summary.keys_present
    end

    test "includes data size in summary" do
      data = %{test: "data"}
      report = Ethics.compliance_report(:detection, data)

      assert is_integer(report.data_summary.data_size)
      assert report.data_summary.data_size > 0
    end

    test "handles non-map data gracefully" do
      report = Ethics.compliance_report(:detection, "string_data")

      assert report.data_summary == %{keys_present: [], data_size: 0}
    end

    test "always includes ethics config matching current config" do
      report = Ethics.compliance_report(:test, %{})
      assert report.ethics_config == Ethics.current_config()
    end
  end
end
