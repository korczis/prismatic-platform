defmodule Sparkline.Vision.Safety.HallucinationGuardTest do
  use ExUnit.Case, async: true
  alias Sparkline.Vision.Safety.HallucinationGuard

  @ocr_confidence_threshold 0.70

  describe "apply_guard/1" do
    test "marks low confidence text as UNREADABLE" do
      perception_result = %{
        text_regions: [
          %{text: "High confidence text", confidence: 0.95, position: {10, 20}},
          %{text: "Low confidence text", confidence: 0.45, position: {30, 40}},
          %{text: "Borderline text", confidence: 0.69, position: {50, 60}}
        ]
      }

      assert {:ok, guarded} = HallucinationGuard.apply_guard(perception_result)

      # High confidence should pass
      assert Enum.at(guarded.text_regions, 0).text == "High confidence text"
      assert Enum.at(guarded.text_regions, 0).guard_passed == true

      # Low confidence should be marked
      assert Enum.at(guarded.text_regions, 1).text == "[UNREADABLE]"
      assert Enum.at(guarded.text_regions, 1).marked_unreadable == true
      assert Enum.at(guarded.text_regions, 1).original_attempt == "Low confidence text"
      assert Enum.at(guarded.text_regions, 1).original_confidence == 0.45

      # Just below threshold should also be marked
      assert Enum.at(guarded.text_regions, 2).text == "[UNREADABLE]"
      assert Enum.at(guarded.text_regions, 2).marked_unreadable == true
    end

    test "preserves original OCR attempts in metadata" do
      perception_result = %{
        text_regions: [
          %{text: "Fuzzy text attempt", confidence: 0.35, bounds: {0, 0, 100, 50}}
        ]
      }

      assert {:ok, guarded} = HallucinationGuard.apply_guard(perception_result)

      region = Enum.at(guarded.text_regions, 0)
      assert region.original_attempt == "Fuzzy text attempt"
      assert region.original_confidence == 0.35
      assert region.bounds == {0, 0, 100, 50}
      assert region.reason =~ "below threshold"
    end

    test "generates warnings for unreadable regions" do
      perception_result = %{
        text_regions: [
          %{text: "Text 1", confidence: 0.30},
          %{text: "Text 2", confidence: 0.40},
          %{text: "Text 3", confidence: 0.85}
        ]
      }

      assert {:ok, guarded} = HallucinationGuard.apply_guard(perception_result)

      assert length(guarded.hallucination_guard_warnings) == 1
      warning = hd(guarded.hallucination_guard_warnings)
      assert warning.type == :hallucination_guard
      assert warning.severity == :warning
      assert warning.message =~ "2 text region(s) marked as [UNREADABLE]"
      assert warning.threshold == @ocr_confidence_threshold
    end

    test "generates comprehensive metadata" do
      perception_result = %{
        text_regions: [
          %{text: "Good", confidence: 0.90},
          %{text: "Bad", confidence: 0.40}
        ],
        ocr_blocks: [
          %{text: "OCR Good", confidence: 0.75},
          %{text: "OCR Bad", confidence: 0.55}
        ]
      }

      assert {:ok, guarded} = HallucinationGuard.apply_guard(perception_result)

      metadata = guarded.hallucination_guard_metadata
      assert metadata.total_regions == 4
      assert metadata.readable_regions == 2
      assert metadata.unreadable_regions == 2
      assert metadata.threshold_used == @ocr_confidence_threshold
      assert length(metadata.original_attempts) == 2
      assert metadata.guard_version == "1.0.0"
    end

    test "handles empty perception result" do
      assert {:ok, guarded} = HallucinationGuard.apply_guard(%{})

      assert guarded.text_regions == []
      assert guarded.ocr_blocks == []
      assert guarded.guard_applied == true
      assert guarded.hallucination_guard_warnings == []
    end

    test "exactly at threshold passes" do
      perception_result = %{
        text_regions: [
          %{text: "Exactly at threshold", confidence: 0.70}
        ]
      }

      assert {:ok, guarded} = HallucinationGuard.apply_guard(perception_result)

      region = Enum.at(guarded.text_regions, 0)
      assert region.text == "Exactly at threshold"
      assert region.guard_passed == true
      refute Map.has_key?(region, :marked_unreadable)
    end
  end

  describe "mark_low_confidence_region/1" do
    test "creates proper marked region structure" do
      region = %{
        text: "Original text",
        confidence: 0.45,
        position: {100, 200},
        bounds: {100, 200, 300, 250}
      }

      marked = HallucinationGuard.mark_low_confidence_region(region)

      assert marked.text == "[UNREADABLE]"
      assert marked.original_attempt == "Original text"
      assert marked.original_confidence == 0.45
      assert marked.marked == true
      assert marked.position == {100, 200}
      assert marked.bounds == {100, 200, 300, 250}
      assert marked.reason =~ "0.45 below threshold 0.7"
      assert is_struct(marked.marked_at, DateTime)
    end
  end

  describe "verify_no_hallucinations/1" do
    test "passes when all low confidence regions are marked" do
      guarded_result = %{
        text_regions: [
          %{text: "Good", confidence: 0.90},
          %{text: "[UNREADABLE]", confidence: 0.30, marked_unreadable: true}
        ]
      }

      assert :ok = HallucinationGuard.verify_no_hallucinations(guarded_result)
    end

    test "fails when low confidence region is not marked" do
      guarded_result = %{
        text_regions: [
          %{text: "Good", confidence: 0.90},
          %{text: "Should be marked", confidence: 0.30, marked_unreadable: false}
        ]
      }

      assert {:error, violations} = HallucinationGuard.verify_no_hallucinations(guarded_result)
      assert length(violations) == 1
      assert hd(violations).type == :unmarked_low_confidence
      assert hd(violations).confidence == 0.30
    end

    test "detects violations in OCR blocks too" do
      guarded_result = %{
        text_regions: [],
        ocr_blocks: [
          %{text: "Unmarked low conf", confidence: 0.50}
        ]
      }

      assert {:error, violations} = HallucinationGuard.verify_no_hallucinations(guarded_result)
      assert length(violations) == 1
    end
  end

  describe "generate_audit_report/1" do
    test "generates comprehensive audit report" do
      guarded_result = %{
        text_regions: [
          %{text: "Good", confidence: 0.90, guard_passed: true},
          %{
            text: "[UNREADABLE]",
            confidence: 0.30,
            marked_unreadable: true,
            original_attempt: "Bad",
            original_confidence: 0.30
          }
        ],
        ocr_blocks: [
          %{text: "OCR Good", confidence: 0.75, guard_passed: true}
        ],
        hallucination_guard_warnings: [
          %{type: :test, message: "Test warning"}
        ]
      }

      report = HallucinationGuard.generate_audit_report(guarded_result)

      assert report.guard_version == "1.0.0"
      assert report.configuration.ocr_confidence_threshold == 0.70
      assert report.statistics.total_regions_processed == 3
      assert report.statistics.regions_passed == 2
      assert report.statistics.regions_marked_unreadable == 1
      assert report.statistics.regions_marked_inference == 0

      assert length(report.unreadable_regions) == 1
      unreadable = hd(report.unreadable_regions)
      assert unreadable.original_text == "Bad"
      assert unreadable.confidence == 0.30

      assert report.confidence_distribution.min == 0.30
      assert report.confidence_distribution.max == 0.90
      assert report.confidence_distribution.below_threshold == 1
      assert report.confidence_distribution.above_threshold == 2
    end
  end

  describe "get_safety_summary/1" do
    test "generates human-readable summary" do
      guarded_result = %{
        hallucination_guard_metadata: %{
          total_regions: 10,
          readable_regions: 7,
          unreadable_regions: 3
        },
        hallucination_guard_warnings: [
          %{message: "3 regions marked unreadable"}
        ]
      }

      summary = HallucinationGuard.get_safety_summary(guarded_result)

      assert summary =~ "Processed 10 text regions"
      assert summary =~ "7 regions passed confidence threshold"
      assert summary =~ "3 regions marked as [UNREADABLE]"
      assert summary =~ "Warnings:"
      assert summary =~ "3 regions marked unreadable"
    end

    test "handles empty result gracefully" do
      summary = HallucinationGuard.get_safety_summary(%{})
      assert summary == ""
    end
  end

  describe "validate/2 - existing functionality" do
    test "validates text visibility against perception data" do
      extracted_content = %{
        visible_text: %{
          heading: %{text: "Test Heading", confidence: 0.85},
          body: %{text: "Low conf text", confidence: 0.45}
        },
        sources: [],
        inferences: []
      }

      perception_result = %{
        raw_text: "Test Heading Some other text"
      }

      assert {:ok, validated} = HallucinationGuard.validate(extracted_content, perception_result)

      # High confidence text should remain
      assert validated.visible_text.heading.text == "Test Heading"

      # Low confidence text should be marked as unreadable
      assert validated.visible_text.body.text == "[UNREADABLE]"
      assert validated.visible_text.body.marked_unreadable == true
    end

    test "validates sources are visible" do
      extracted_content = %{
        visible_text: %{},
        sources: [
          %{text: "Wikipedia"},
          %{text: "FakeSource"}
        ]
      }

      perception_result = %{
        raw_text: "Source: Wikipedia, Data from official records"
      }

      assert {:ok, validated} = HallucinationGuard.validate(extracted_content, perception_result)

      # Wikipedia should be verified
      assert Enum.at(validated.sources, 0).verified == true

      # FakeSource should be unverified
      assert Enum.at(validated.sources, 1).verified == false
      assert Enum.at(validated.sources, 1).marked_as_inference == true
    end

    test "labels inferences appropriately" do
      extracted_content = %{
        visible_text: %{},
        visual_elements: %{
          charts: [
            %{visual_trend: "upward"}
          ]
        }
      }

      perception_result = %{}

      assert {:ok, validated} = HallucinationGuard.validate(extracted_content, perception_result)

      assert length(validated.inferences) > 0
      inference = hd(validated.inferences)
      assert inference.type == :chart_trend
      assert inference.label == "[INFERENCE]"
      assert inference.confidence == 0.7
    end

    test "collects warnings appropriately" do
      extracted_content = %{
        visible_text: %{
          text1: %{text: "Low", confidence: 0.30}
        },
        sources: [
          %{text: "Unverified"}
        ]
      }

      perception_result = %{raw_text: ""}

      assert {:ok, validated} = HallucinationGuard.validate(extracted_content, perception_result)

      assert length(validated.warnings) > 0
      assert Enum.any?(validated.warnings, &(&1.type == :unreadable_content))
      assert Enum.any?(validated.warnings, &(&1.type == :unverified_sources))
    end
  end

  describe "integration scenarios" do
    test "handles complex multi-region document" do
      perception_result = %{
        text_regions: [
          %{text: "Header", confidence: 0.95, position: {0, 0}},
          %{text: "Subheader", confidence: 0.88, position: {0, 50}},
          %{text: "Paragraph 1", confidence: 0.72, position: {0, 100}},
          %{text: "Blurry footer", confidence: 0.25, position: {0, 500}}
        ],
        ocr_blocks: [
          %{text: "Table cell 1", confidence: 0.80, bounds: {100, 200, 200, 250}},
          %{text: "Table cell 2", confidence: 0.65, bounds: {200, 200, 300, 250}},
          %{text: "Caption", confidence: 0.55, bounds: {100, 260, 300, 280}}
        ]
      }

      assert {:ok, guarded} = HallucinationGuard.apply_guard(perception_result)

      # Verify correct marking
      assert Enum.at(guarded.text_regions, 0).guard_passed == true
      assert Enum.at(guarded.text_regions, 1).guard_passed == true
      assert Enum.at(guarded.text_regions, 2).guard_passed == true
      assert Enum.at(guarded.text_regions, 3).text == "[UNREADABLE]"

      assert Enum.at(guarded.ocr_blocks, 0).guard_passed == true
      assert Enum.at(guarded.ocr_blocks, 1).text == "[UNREADABLE]"
      assert Enum.at(guarded.ocr_blocks, 2).text == "[UNREADABLE]"

      # Verify metadata
      metadata = guarded.hallucination_guard_metadata
      assert metadata.total_regions == 7
      assert metadata.readable_regions == 4
      assert metadata.unreadable_regions == 3

      # Verify audit report
      report = HallucinationGuard.generate_audit_report(guarded)
      assert length(report.unreadable_regions) == 3
      assert report.confidence_distribution.mean > 0
    end

    test "zero tolerance - no interpolation allowed" do
      # Test that we NEVER try to guess or interpolate
      perception_result = %{
        text_regions: [
          # Just below threshold
          %{text: "Par_ially re_dable", confidence: 0.68}
        ]
      }

      assert {:ok, guarded} = HallucinationGuard.apply_guard(perception_result)

      # Should be marked as unreadable, not partially filled
      region = Enum.at(guarded.text_regions, 0)
      assert region.text == "[UNREADABLE]"
      assert region.original_attempt == "Par_ially re_dable"

      # Verify no interpolation occurred
      refute String.contains?(region.text, "Partially readable")
      refute String.contains?(region.text, "Par")
    end
  end
end
