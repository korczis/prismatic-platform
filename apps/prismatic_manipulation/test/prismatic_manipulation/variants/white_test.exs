defmodule PrismaticManipulation.Variants.WhiteTest do
  use ExUnit.Case, async: true

  alias PrismaticManipulation.Variants.White

  describe "variant_name/0" do
    test "returns :white" do
      assert White.variant_name() == :white
    end
  end

  describe "allowed_operations/0" do
    test "includes detection operations" do
      ops = White.allowed_operations()
      assert :detect in ops
      assert :detect_batch in ops
      assert :detect_stream in ops
    end

    test "includes protection operations" do
      ops = White.allowed_operations()
      assert :protect in ops
      assert :alert in ops
    end

    test "includes query operations" do
      ops = White.allowed_operations()
      assert :list_techniques in ops
      assert :get_technique in ops
      assert :countermeasures in ops
    end

    test "includes system operations" do
      ops = White.allowed_operations()
      assert :health in ops
      assert :stats in ops
    end

    test "does not include GRAY operations" do
      ops = White.allowed_operations()
      refute :analyze in ops
      refute :model_technique in ops
      refute :simulate_controlled in ops
    end

    test "does not include BLACK operations" do
      ops = White.allowed_operations()
      refute :collect_evidence in ops
      refute :hunt_threats in ops
      refute :forensic_analyze in ops
    end
  end

  describe "rate_limits/0" do
    test "returns rate limits for detect" do
      limits = White.rate_limits()
      assert limits[:detect][:requests] == 100
      assert limits[:detect][:window_seconds] == 60
    end

    test "returns rate limits for detect_batch" do
      limits = White.rate_limits()
      assert limits[:detect_batch][:requests] == 20
    end

    test "returns rate limits for protect" do
      limits = White.rate_limits()
      assert limits[:protect][:requests] == 50
    end
  end

  describe "authorize/2" do
    test "authorizes allowed operations" do
      {:ok, auth} = White.authorize(:detect, %{})
      assert auth.variant == :white
      assert auth.operation == :detect
      assert auth.constraints != nil
    end

    test "rejects disallowed operations" do
      {:error, reason} = White.authorize(:analyze, %{})
      assert reason == {:operation_not_allowed, :analyze}
    end

    test "includes constraints for detect" do
      {:ok, auth} = White.authorize(:detect, %{})
      assert auth.constraints[:max_content_size] == 100_000
      assert auth.constraints[:include_raw_evidence] == false
    end

    test "includes constraints for detect_batch" do
      {:ok, auth} = White.authorize(:detect_batch, %{})
      assert auth.constraints[:max_batch_size] == 100
      assert auth.constraints[:max_concurrency] == 10
    end

    test "sets expiration time" do
      {:ok, auth} = White.authorize(:detect, %{})
      assert DateTime.compare(auth.expires_at, auth.authorized_at) == :gt
    end
  end

  describe "list_techniques/1" do
    test "returns only WHITE-authorized techniques" do
      techniques = White.list_techniques([])

      for technique <- techniques do
        assert technique.id != nil
        assert technique.name != nil
        assert technique.category != nil
      end
    end

    test "filters by category" do
      techniques = White.list_techniques(category: :emotional)

      for technique <- techniques do
        assert technique.category == :emotional
      end
    end

    test "sanitizes technique details" do
      techniques = White.list_techniques([])

      # Techniques should not expose internal details
      for technique <- techniques do
        refute Map.has_key?(technique, :indicators)
        refute Map.has_key?(technique, :signatures)
      end
    end
  end

  describe "protect/3" do
    setup do
      detection = %{
        detected: true,
        confidence: 0.75,
        technique_matches: [
          %{
            technique: %{
              id: "emotional.fear",
              name: "Fear-Based Manipulation",
              category: :emotional,
              description: "Uses fear to influence"
            },
            confidence: 0.75,
            category: :emotional
          }
        ]
      }

      {:ok, detection: detection}
    end

    test "creates protection with annotations", %{detection: detection} do
      {:ok, protected} = White.protect("test content", detection, [])

      assert protected.manipulation_detected == true
      assert protected.confidence == 0.75
      assert length(protected.annotations) == 1
    end

    test "includes warnings for high confidence matches", %{detection: detection} do
      {:ok, protected} = White.protect("test content", detection, [])

      assert length(protected.warnings) >= 1
      warning = hd(protected.warnings)
      assert warning.level in [:medium, :high]
    end

    test "includes educational content when manipulation detected", %{detection: detection} do
      {:ok, protected} = White.protect("test content", detection, [])

      assert protected.education != nil
      assert protected.education.tips != nil
    end

    test "respects protection level option", %{detection: detection} do
      {:ok, minimal} = White.protect("test", detection, protection_level: :minimal)
      {:ok, comprehensive} = White.protect("test", detection, protection_level: :comprehensive)

      minimal_annotation = hd(minimal.annotations)
      comprehensive_annotation = hd(comprehensive.annotations)

      # Minimal should have fewer fields
      refute Map.has_key?(minimal_annotation, :countermeasures)
      assert Map.has_key?(comprehensive_annotation, :countermeasures)
    end
  end

  describe "alert/2" do
    test "creates alert for detection" do
      detection = %{
        detected: true,
        confidence: 0.85,
        technique_matches: [
          %{
            technique: %{
              id: "emotional.urgency",
              name: "Artificial Urgency",
              category: :emotional,
              description: "Creates false time pressure"
            },
            confidence: 0.85,
            category: :emotional
          }
        ],
        recommendations: ["Take time before deciding"]
      }

      {:ok, alert} = White.alert(detection, [])

      assert alert.id != nil
      assert alert.type == :manipulation_detected
      assert alert.severity == :high
      assert alert.variant == :white
      assert length(alert.detected_techniques) == 1
    end

    test "calculates severity based on confidence" do
      high_conf = %{detected: true, confidence: 0.9, technique_matches: [], recommendations: []}
      medium_conf = %{detected: true, confidence: 0.6, technique_matches: [], recommendations: []}
      low_conf = %{detected: true, confidence: 0.3, technique_matches: [], recommendations: []}

      {:ok, high_alert} = White.alert(high_conf, [])
      {:ok, medium_alert} = White.alert(medium_conf, [])
      {:ok, low_alert} = White.alert(low_conf, [])

      assert high_alert.severity == :critical
      assert medium_alert.severity == :medium
      assert low_alert.severity == :low
    end

    test "includes countermeasures" do
      detection = %{
        detected: true,
        confidence: 0.7,
        technique_matches: [
          %{
            technique: %{id: "emotional.urgency", name: "Urgency", category: :emotional, description: ""},
            confidence: 0.7,
            category: :emotional
          }
        ],
        recommendations: []
      }

      {:ok, alert} = White.alert(detection, [])

      assert is_list(alert.countermeasures)
    end

    test "includes educational links" do
      detection = %{detected: false, confidence: 0.0, technique_matches: [], recommendations: []}

      {:ok, alert} = White.alert(detection, [])

      assert length(alert.educational_links) > 0
    end
  end

  describe "post_process/2" do
    test "enhances recommendations" do
      result = %{
        detected: true,
        recommendations: ["Custom recommendation"],
        education: nil
      }

      {:ok, processed} = White.post_process(result, %{})

      assert length(processed.recommendations) > 1
      assert "Custom recommendation" in processed.recommendations
    end

    test "generates education for detected manipulation" do
      result = %{
        detected: true,
        confidence: 0.7,
        recommendations: [],
        technique_matches: [
          %{category: :emotional, technique: %{name: "Fear"}, confidence: 0.7}
        ]
      }

      {:ok, processed} = White.post_process(result, %{})

      assert processed.education != nil
      assert processed.education.what_is_manipulation != nil
    end

    test "returns nil education when no manipulation detected" do
      result = %{
        detected: false,
        confidence: 0.0,
        recommendations: [],
        technique_matches: []
      }

      {:ok, processed} = White.post_process(result, %{})

      assert processed.education == nil
    end
  end
end
