defmodule SparklineWeb.Components.VisionResultsTest do
  use SparklineWeb.ConnCase, async: true
  import Phoenix.LiveViewTest
  import Phoenix.Component
  alias SparklineWeb.Components.VisionResults

  describe "vision_results/1" do
    test "renders summary card with confidence display" do
      result = build_test_result()

      assigns = %{result: result}

      html =
        rendered_to_string(~H"""
        <VisionResults.vision_results result={@result} id="test-results" />
        """)

      assert html =~ "Vision Analysis Results"
      # Final confidence
      assert html =~ "52.5%"
      # Base confidence
      assert html =~ "reduced from 75.0%"
      # Cost
      assert html =~ "$0.18"
    end

    test "shows high risk warning when truth laundering detected" do
      result = build_test_result(truth_laundering_risk: :high)
      assigns = %{result: result}

      html =
        rendered_to_string(~H"""
        <VisionResults.vision_results result={@result} id="test-results" />
        """)

      assert html =~ "HIGH RISK"
      assert html =~ "Truth Laundering Detected"
      assert html =~ "Visual authority"
      assert html =~ "exceeds evidence strength"
    end

    test "shows educational warnings for high risk" do
      result = build_test_result(truth_laundering_risk: :high)
      assigns = %{result: result}

      html =
        rendered_to_string(~H"""
        <VisionResults.vision_results result={@result} id="test-results" />
        """)

      assert html =~ "What this means:"
      assert html =~ "Professional presentation does not guarantee accuracy"
      assert html =~ "Recommendation:"
      assert html =~ "Look for: peer review"
    end

    test "renders perception details section" do
      result = build_test_result()
      assigns = %{result: result}

      html =
        rendered_to_string(~H"""
        <VisionResults.vision_results result={@result} id="test-results" />
        """)

      assert html =~ "Perception Results"
      assert html =~ "Text Extracted (OCR)"
      assert html =~ "Market Data Analysis"
      assert html =~ "92.0% confidence"
    end

    test "marks low confidence text as UNREADABLE" do
      result = build_test_result()
      # Add a low confidence region
      result =
        put_in(result.perception.text_regions, [
          %{text: "Clear text", confidence: 0.9},
          %{text: "Unclear text", confidence: 0.3}
        ])

      assigns = %{result: result}

      html =
        rendered_to_string(~H"""
        <VisionResults.vision_results result={@result} id="test-results" />
        """)

      assert html =~ "Clear text"
      assert html =~ "[UNREADABLE]"
      assert html =~ "30.0% confidence"
      assert html =~ "too low"
    end

    test "displays technical details section" do
      result = build_test_result()
      assigns = %{result: result}

      html =
        rendered_to_string(~H"""
        <VisionResults.vision_results result={@result} id="test-results" />
        """)

      assert html =~ "Technical Analysis"
      assert html =~ "Confidence Breakdown"
      assert html =~ "Base epistemic:"
      assert html =~ "Truth laundering:"
      assert html =~ "-15.0%"
    end

    test "shows cost breakdown in technical section" do
      result = build_test_result()
      assigns = %{result: result}

      html =
        rendered_to_string(~H"""
        <VisionResults.vision_results result={@result} id="test-results" />
        """)

      assert html =~ "Cost Breakdown"
      assert html =~ "OCR (Tesseract):"
      assert html =~ "$0.00"
      assert html =~ "Vision LLM (GPT-4V):"
      assert html =~ "$0.15"
    end

    test "displays provider details" do
      result = build_test_result()
      assigns = %{result: result}

      html =
        rendered_to_string(~H"""
        <VisionResults.vision_results result={@result} id="test-results" />
        """)

      assert html =~ "Provider Details"
      assert html =~ "Tesseract 5.0"
      assert html =~ "OpenAI GPT-4V"
      # Processing time
      assert html =~ "2.3s"
    end

    test "shows visual authority gap visualization" do
      result = build_test_result(truth_laundering_risk: :high)
      assigns = %{result: result}

      html =
        rendered_to_string(~H"""
        <VisionResults.vision_results result={@result} id="test-results" />
        """)

      assert html =~ "Visual Authority Gap"
      assert html =~ "Visual Authority"
      assert html =~ "0.85"
      assert html =~ "Evidence Strength"
      assert html =~ "0.45"
      assert html =~ "Gap: 0.4"
    end

    test "does not show warnings for low risk" do
      result = build_test_result(truth_laundering_risk: :low)
      assigns = %{result: result}

      html =
        rendered_to_string(~H"""
        <VisionResults.vision_results result={@result} id="test-results" />
        """)

      refute html =~ "Truth Laundering Detected"
      refute html =~ "HIGH RISK"
      refute html =~ "What this means:"
    end
  end

  # Helper functions

  defp build_test_result(opts \\ []) do
    risk_level = Keyword.get(opts, :truth_laundering_risk, :high)

    %{
      image_url: "https://example.com/test.jpg",
      base_epistemic_confidence: 0.75,
      epistemic_context: %{},
      perception: %{
        text_regions: [
          %{text: "Market Data Analysis", confidence: 0.92},
          %{text: "Q4 Revenue: $2.5M", confidence: 0.78},
          %{text: "[Unclear region]", confidence: 0.35}
        ],
        scene_description: "Professional infographic with charts",
        ocr_confidence: 0.75,
        vision_confidence: 0.85,
        visual_elements: %{
          charts: 3,
          text_blocks: 4
        },
        extracted_content: %{}
      },
      ocr_results: %{
        text: "Market Data Analysis",
        regions: [],
        confidence: 0.75,
        provider: :tesseract
      },
      vision_llm_results: %{
        scene_description: "Business infographic",
        objects_detected: ["charts", "text"],
        text_summary: "Financial data",
        confidence: 0.85,
        provider: :openai
      },
      hallucination_guard: %{
        marked_regions: [],
        unreadable_count: 1,
        warnings: [],
        audit_trail: %{},
        guard_applied: true
      },
      truth_laundering: build_laundering_data(risk_level),
      confidence: %{
        base: 0.75,
        final: 0.525,
        adjustments: [
          %{reason: "Truth laundering", value: -0.15},
          %{reason: "Low OCR quality", value: -0.075}
        ],
        provenance: "Base → Adjustments → Final",
        transparency_report: "Confidence reduced due to truth laundering"
      },
      cost: %{
        ocr: Decimal.new("0.00"),
        vision_llm: Decimal.new("0.15"),
        total: Decimal.new("0.18"),
        currency: "USD"
      },
      warnings: [],
      recommendations: %{
        for_creators: [],
        for_consumers: [],
        verification_steps: []
      },
      timestamp: DateTime.utc_now(),
      request_id: "test-123",
      processing_time_ms: 2300
    }
  end

  defp build_laundering_data(:none) do
    %{
      risk_level: :none,
      visual_authority_score: 0.5,
      evidence_strength_score: 0.5,
      authority_gap: 0.0,
      warning_message: "",
      educational_context: "",
      specific_concerns: []
    }
  end

  defp build_laundering_data(:low) do
    %{
      risk_level: :low,
      visual_authority_score: 0.6,
      evidence_strength_score: 0.5,
      authority_gap: 0.1,
      warning_message: "Minor visual authority gap detected",
      educational_context: "Visual presentation slightly exceeds evidence",
      specific_concerns: ["Minor presentation concerns"]
    }
  end

  defp build_laundering_data(:high) do
    %{
      risk_level: :high,
      visual_authority_score: 0.85,
      evidence_strength_score: 0.45,
      authority_gap: 0.4,
      warning_message:
        "This content appears highly authoritative visually but underlying evidence strength is moderate.",
      educational_context:
        "Professional presentation does not guarantee accuracy. The visual polish significantly exceeds evidence strength.",
      specific_concerns: [
        "No data sources cited",
        "Visual design implies unwarranted authority"
      ]
    }
  end

  defp build_laundering_data(:critical) do
    %{
      risk_level: :critical,
      visual_authority_score: 0.95,
      evidence_strength_score: 0.25,
      authority_gap: 0.7,
      warning_message: "CRITICAL: Extreme visual authority with minimal evidence",
      educational_context:
        "This content uses highly sophisticated visual design to mask lack of evidence",
      specific_concerns: [
        "No verifiable sources",
        "Extreme visual manipulation",
        "Likely misleading content"
      ]
    }
  end
end
