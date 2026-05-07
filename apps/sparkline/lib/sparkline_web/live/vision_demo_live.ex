defmodule SparklineWeb.VisionDemoLive do
  @moduledoc """
  Demo LiveView for testing the Vision Results component with progressive disclosure.
  """
  use SparklineWeb, :live_view
  alias SparklineWeb.Components.VisionResults

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, result: build_demo_result())}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto px-4 py-8">
      <h1 class="text-2xl font-bold text-gray-900 dark:text-gray-100 mb-8">
        Vision Analysis Demo
      </h1>
      
    <!-- Vision Results Component -->
      <VisionResults.vision_results result={@result} id="demo-vision-results" />
      
    <!-- Demo Controls -->
      <div class="mt-8 p-4 bg-gray-100 dark:bg-gray-800 rounded-lg">
        <h3 class="text-sm font-semibold text-gray-700 dark:text-gray-300 mb-3">Demo Controls</h3>
        <div class="flex gap-3">
          <button
            phx-click="toggle-risk"
            class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 text-sm"
          >
            Toggle Risk Level
          </button>
          <button
            phx-click="adjust-confidence"
            class="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 text-sm"
          >
            Adjust Confidence
          </button>
          <button
            phx-click="add-warning"
            class="px-4 py-2 bg-yellow-600 text-white rounded-lg hover:bg-yellow-700 text-sm"
          >
            Add Warning
          </button>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("toggle-risk", _params, socket) do
    result = socket.assigns.result
    current_risk = result.truth_laundering.risk_level

    new_risk =
      case current_risk do
        :none -> :low
        :low -> :medium
        :medium -> :high
        :high -> :critical
        :critical -> :none
      end

    updated_result =
      put_in(result.truth_laundering.risk_level, new_risk)
      |> update_laundering_scores(new_risk)

    {:noreply, assign(socket, result: updated_result)}
  end

  @impl true
  def handle_event("adjust-confidence", _params, socket) do
    result = socket.assigns.result
    current_final = result.confidence.final

    new_final = if current_final > 0.3, do: current_final - 0.1, else: 0.9

    updated_result = put_in(result.confidence.final, new_final)

    {:noreply, assign(socket, result: updated_result)}
  end

  @impl true
  def handle_event("add-warning", _params, socket) do
    result = socket.assigns.result
    concerns = result.truth_laundering.specific_concerns

    new_concern = "Demo concern added at #{DateTime.utc_now() |> DateTime.to_string()}"
    updated_concerns = [new_concern | concerns] |> Enum.take(5)

    updated_result = put_in(result.truth_laundering.specific_concerns, updated_concerns)

    {:noreply, assign(socket, result: updated_result)}
  end

  # Private functions

  defp build_demo_result do
    %{
      image_url: "https://example.com/demo-image.jpg",
      base_epistemic_confidence: 0.75,
      epistemic_context: %{},
      perception: %{
        text_regions: [
          %{text: "Market Data Analysis", confidence: 0.92},
          %{text: "Q4 Revenue: $2.5M", confidence: 0.78},
          %{text: "[Unclear text region]", confidence: 0.35},
          %{text: "Growth Rate: 15%", confidence: 0.88}
        ],
        scene_description:
          "Professional infographic with bar charts showing financial data. " <>
            "Corporate branding present with blue and gray color scheme. " <>
            "Statistical visualizations include pie charts and trend lines.",
        ocr_confidence: 0.75,
        vision_confidence: 0.85,
        visual_elements: %{
          charts: 3,
          logos: 1,
          text_blocks: 4,
          colors: ["blue", "gray", "white"]
        },
        extracted_content: %{
          title: "Market Data Analysis",
          revenue: "$2.5M",
          growth: "15%"
        }
      },
      ocr_results: %{
        text: "Market Data Analysis Q4 Revenue: $2.5M Growth Rate: 15%",
        regions: [],
        confidence: 0.75,
        provider: :tesseract
      },
      vision_llm_results: %{
        scene_description: "Professional business infographic",
        objects_detected: ["charts", "text", "logos"],
        text_summary: "Financial performance data for Q4",
        confidence: 0.85,
        provider: :openai
      },
      hallucination_guard: %{
        marked_regions: [
          %{text: "[UNREADABLE]", original: "[Unclear text region]", reason: "Low OCR confidence"}
        ],
        unreadable_count: 1,
        warnings: ["1 text region marked as unreadable due to low confidence"],
        audit_trail: %{
          checked_at: DateTime.utc_now(),
          regions_checked: 4,
          regions_modified: 1
        },
        guard_applied: true
      },
      truth_laundering: %{
        risk_level: :high,
        visual_authority_score: 0.85,
        evidence_strength_score: 0.45,
        authority_gap: 0.40,
        warning_message:
          "This content appears highly authoritative visually but underlying evidence strength is moderate.",
        educational_context:
          "Professional presentation does not guarantee accuracy. The visual polish of this content " <>
            "significantly exceeds the strength of the underlying evidence, which may mislead viewers " <>
            "into accepting claims without sufficient scrutiny.",
        specific_concerns: [
          "No data sources cited for revenue figures",
          "Growth rate lacks time period context",
          "Visual design implies authority not supported by evidence"
        ]
      },
      confidence: %{
        base: 0.75,
        final: 0.525,
        adjustments: [
          %{reason: "Truth laundering", value: -0.15},
          %{reason: "Low OCR quality", value: -0.075}
        ],
        provenance:
          "Base epistemic (0.75) → Truth laundering penalty (-0.15) → OCR quality adjustment (-0.075) → Final (0.525)",
        transparency_report:
          "Confidence reduced due to high visual authority gap and OCR quality issues"
      },
      cost: %{
        ocr: Decimal.new("0.00"),
        vision_llm: Decimal.new("0.15"),
        total: Decimal.new("0.18"),
        currency: "USD"
      },
      warnings: [
        %{
          type: :truth_laundering,
          severity: :high,
          message: "Visual authority exceeds evidence strength",
          source: :truth_launcher
        },
        %{
          type: :ocr_quality,
          severity: :medium,
          message: "Some text regions have low confidence",
          source: :hallucination_guard
        }
      ],
      recommendations: %{
        for_creators: [
          "Add data source citations",
          "Include methodology transparency",
          "Reduce visual authority claims"
        ],
        for_consumers: [
          "Verify data independently",
          "Look for peer review",
          "Check primary sources"
        ],
        verification_steps: [
          "Cross-reference revenue figures",
          "Verify time periods",
          "Check company reports"
        ]
      },
      timestamp: DateTime.utc_now(),
      request_id: "demo-#{:rand.uniform(10000)}",
      processing_time_ms: 2300
    }
  end

  defp update_laundering_scores(result, :none) do
    result
    |> put_in([:truth_laundering, :visual_authority_score], 0.5)
    |> put_in([:truth_laundering, :evidence_strength_score], 0.5)
    |> put_in([:truth_laundering, :authority_gap], 0.0)
  end

  defp update_laundering_scores(result, :low) do
    result
    |> put_in([:truth_laundering, :visual_authority_score], 0.6)
    |> put_in([:truth_laundering, :evidence_strength_score], 0.5)
    |> put_in([:truth_laundering, :authority_gap], 0.1)
  end

  defp update_laundering_scores(result, :medium) do
    result
    |> put_in([:truth_laundering, :visual_authority_score], 0.7)
    |> put_in([:truth_laundering, :evidence_strength_score], 0.45)
    |> put_in([:truth_laundering, :authority_gap], 0.25)
  end

  defp update_laundering_scores(result, :high) do
    result
    |> put_in([:truth_laundering, :visual_authority_score], 0.85)
    |> put_in([:truth_laundering, :evidence_strength_score], 0.45)
    |> put_in([:truth_laundering, :authority_gap], 0.40)
  end

  defp update_laundering_scores(result, :critical) do
    result
    |> put_in([:truth_laundering, :visual_authority_score], 0.95)
    |> put_in([:truth_laundering, :evidence_strength_score], 0.35)
    |> put_in([:truth_laundering, :authority_gap], 0.60)
  end
end
