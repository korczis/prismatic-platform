# REAL:SIMULATION_OK - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Sparkline.Vision.Providers.Mock do
  @moduledoc """
  Mock provider for testing vision analysis without making real API calls.

  This module simulates various OCR and vision analysis scenarios for testing:
  - High quality results
  - Low quality/poor OCR
  - Truth laundering detection
  - API errors and timeouts
  - Cost variations

  ## Usage

  Configure in test environment:

      config :sparkline, :vision_provider, Sparkline.Vision.Providers.Mock

  Or specify directly in tests:

      Analyzer.analyze(url, provider: Sparkline.Vision.Providers.Mock)

  ## Mock Quality Levels

  Pass `mock_quality` option to simulate different scenarios:

  - `:high` - High quality OCR and vision results
  - `:low` - Poor OCR quality triggering hallucination guard
  - `:truth_laundering` - Professional graphics with misleading content
  - `:error` - Simulates API errors
  - `:timeout` - Simulates timeouts
  - `:expensive` - High cost near budget limits
  """

  require Logger
  alias Sparkline.Util.Coerce

  @doc """
  Mock OCR analysis that returns configurable results based on options.
  """
  def ocr_analysis(image_url, opts \\ []) do
    quality = Keyword.get(opts, :mock_quality, :high)
    delay = Keyword.get(opts, :mock_delay, 0)

    # Intentional delay for test mock simulation
    if delay > 0 do
      receive do
      after
        delay -> :ok
      end
    end

    case quality do
      :high ->
        mock_high_quality_ocr(image_url)

      :low ->
        mock_low_quality_ocr(image_url)

      :truth_laundering ->
        mock_truth_laundering_ocr(image_url)

      :error ->
        {:error, %{reason: "Mock API error", code: 500}}

      :timeout ->
        # Intentional delay to simulate timeout scenario in tests
        receive do
        after
          5000 -> :ok
        end

        {:error, %{reason: "Request timeout", code: 504}}

      :expensive ->
        mock_expensive_ocr(image_url)

      custom when is_map(custom) ->
        # Allow custom mock data
        {:ok, Map.merge(default_ocr_response(), custom)}

      _ ->
        mock_high_quality_ocr(image_url)
    end
  end

  @doc """
  Mock vision analysis that returns configurable results.
  """
  def vision_analysis(image_url, extracted_text, opts \\ []) do
    quality = Keyword.get(opts, :mock_quality, :high)
    delay = Keyword.get(opts, :mock_delay, 0)

    # Intentional delay for test mock simulation
    if delay > 0 do
      receive do
      after
        delay -> :ok
      end
    end

    case quality do
      :high ->
        mock_high_quality_vision(image_url, extracted_text)

      :low ->
        mock_low_quality_vision(image_url, extracted_text)

      :truth_laundering ->
        mock_truth_laundering_vision(image_url, extracted_text)

      :error ->
        {:error, %{reason: "Mock vision API error", code: 500}}

      :timeout ->
        # Intentional delay to simulate timeout scenario in tests
        receive do
        after
          5000 -> :ok
        end

        {:error, %{reason: "Vision request timeout", code: 504}}

      :expensive ->
        mock_expensive_vision(image_url, extracted_text)

      custom when is_map(custom) ->
        # Allow custom mock data
        {:ok,
         %{analysis: Map.merge(default_vision_response(), custom), cost: Decimal.new("0.08")}}

      _ ->
        mock_high_quality_vision(image_url, extracted_text)
    end
  end

  @doc """
  Combined analyze function for compatibility with unified provider interface.
  """
  def analyze(image_url, opts \\ []) do
    with {:ok, ocr_result} <- ocr_analysis(image_url, opts),
         {:ok, vision_result} <- vision_analysis(image_url, ocr_result.text, opts) do
      {:ok,
       %{
         text: ocr_result.text,
         confidence: ocr_result.confidence,
         visual_analysis: vision_result.analysis,
         cost: Decimal.add(ocr_result.cost, vision_result.cost)
       }}
    end
  end

  # Private mock response generators

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_high_quality_ocr(_url) do
    {:ok,
     %{
       text: """
       Q4 2024 Financial Report
       Revenue: $4.2M (↑ 32% YoY)
       EBITDA: $1.1M (26% margin)
       Customer Acquisition: 2,847 new
       Churn Rate: 2.3% (↓ from 3.1%)

       Key Insights:
       • Strong organic growth trajectory
       • Improving unit economics
       • Expanding market share
       """,
       confidence: 0.94,
       cost: Decimal.new("0.02"),
       processing_time_ms: 127,
       character_count: 238,
       language: "en"
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_low_quality_ocr(_url) do
    {:ok,
     %{
       text: "Q4 2@24 F1n@nc1al R3p0rt\n??venue: $4.?M (? 32% Y0Y)\nE8ITDA: $l.lM (26% m@rgin)",
       confidence: 0.41,
       cost: Decimal.new("0.02"),
       processing_time_ms: 203,
       character_count: 76,
       language: "en",
       warnings: ["Low confidence OCR", "Multiple unrecognized characters"]
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_truth_laundering_ocr(_url) do
    {:ok,
     %{
       text: """
       BREAKING: 97% of Industry Experts Agree!

       "This changes everything" - Leading Authority*

       Unprecedented 500% Performance Gains**

       *Based on internal survey
       **In specific test conditions

       Trust the Science™
       """,
       confidence: 0.92,
       cost: Decimal.new("0.02"),
       processing_time_ms: 145,
       character_count: 187,
       language: "en"
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_expensive_ocr(_url) do
    {:ok,
     %{
       text: "Premium analysis content requiring expensive processing",
       confidence: 0.88,
       # High cost
       cost: Decimal.new("0.25"),
       processing_time_ms: 450,
       character_count: 52,
       language: "en",
       premium_features_used: ["Enhanced OCR", "Multi-pass processing"]
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_high_quality_vision(_url, text) do
    {:ok,
     %{
       analysis: %{
         visual_elements: [
           "professional bar chart",
           "trend lines with confidence intervals",
           "color-coded data series",
           "clean typography",
           "corporate branding"
         ],
         visual_authority_score: 0.87,
         truth_laundering_indicators: [],
         data_visualization_quality: 0.91,
         chart_types_detected: ["bar", "line"],
         color_scheme: "professional_blue",
         layout_quality: 0.89,
         annotations: %{
           data_points: 24,
           has_legend: true,
           has_axes_labels: true,
           has_title: true
         },
         extracted_data_points: parse_data_from_text(text),
         visual_consistency: 0.92
       },
       cost: Decimal.new("0.08"),
       processing_time_ms: 342
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_low_quality_vision(_url, _text) do
    {:ok,
     %{
       analysis: %{
         visual_elements: [
           "blurry image",
           "low resolution scan",
           "partially visible chart"
         ],
         visual_authority_score: 0.32,
         truth_laundering_indicators: [],
         data_visualization_quality: 0.28,
         chart_types_detected: ["unknown"],
         color_scheme: "grayscale",
         layout_quality: 0.25,
         annotations: %{
           data_points: 3,
           has_legend: false,
           has_axes_labels: false,
           has_title: false
         },
         warnings: [
           "Image quality below threshold",
           "Unable to extract reliable data"
         ],
         visual_consistency: 0.18
       },
       cost: Decimal.new("0.08"),
       processing_time_ms: 187
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_truth_laundering_vision(_url, _text) do
    {:ok,
     %{
       analysis: %{
         visual_elements: [
           "high-end infographic design",
           "professional color gradients",
           "3D charts with shadows",
           "stock photo backgrounds",
           "excessive visual effects"
         ],
         # Very high visual appeal
         visual_authority_score: 0.93,
         truth_laundering_indicators: [
           "Cherry-picked data range",
           "Misleading scale manipulation",
           "Vague source attributions",
           "Emotional imagery overlay",
           "Unsubstantiated percentages",
           "Appeal to unnamed authorities"
         ],
         # Technically well-made
         data_visualization_quality: 0.88,
         chart_types_detected: ["3d_bar", "pie", "custom_infographic"],
         color_scheme: "premium_gradient",
         layout_quality: 0.95,
         annotations: %{
           data_points: 8,
           has_legend: true,
           # Deliberately obscured
           has_axes_labels: false,
           has_title: true,
           title_hyperbolic: true
         },
         manipulation_techniques: [
           "truncated_y_axis",
           "selective_timeframe",
           "correlation_implies_causation"
         ],
         # Low consistency with actual data
         visual_consistency: 0.34
       },
       cost: Decimal.new("0.08"),
       processing_time_ms: 456
     }}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_expensive_vision(_url, _text) do
    {:ok,
     %{
       analysis: %{
         visual_elements: ["complex multi-panel visualization"],
         visual_authority_score: 0.78,
         truth_laundering_indicators: [],
         data_visualization_quality: 0.82,
         chart_types_detected: ["advanced"],
         color_scheme: "custom",
         layout_quality: 0.85,
         annotations: %{
           data_points: 100,
           has_legend: true,
           has_axes_labels: true,
           has_title: true
         },
         premium_analysis: true,
         visual_consistency: 0.88
       },
       # High cost
       cost: Decimal.new("0.18"),
       processing_time_ms: 892
     }}
  end

  defp default_ocr_response do
    %{
      text: "Default mock text",
      confidence: 0.75,
      cost: Decimal.new("0.02"),
      processing_time_ms: 100,
      character_count: 17,
      language: "en"
    }
  end

  defp default_vision_response do
    %{
      visual_elements: ["generic chart"],
      visual_authority_score: 0.70,
      truth_laundering_indicators: [],
      data_visualization_quality: 0.75,
      chart_types_detected: ["bar"],
      color_scheme: "default",
      layout_quality: 0.72,
      annotations: %{
        data_points: 10,
        has_legend: true,
        has_axes_labels: true,
        has_title: true
      },
      visual_consistency: 0.80
    }
  end

  defp parse_data_from_text(text) do
    # Simple regex to extract numbers from text
    numbers =
      Regex.scan(~r/\d+(?:\.\d+)?/, text)
      |> Enum.map(fn [n] ->
        # Use safe coercion that handles both floats and integers
        Coerce.to_float(n, 0.0)
      end)
      |> Enum.take(10)

    if Enum.any?(numbers) do
      %{
        values: numbers,
        count: Enum.count(numbers),
        # Safe with default
        min: Enum.min(numbers, fn -> 0.0 end),
        # Safe with default
        max: Enum.max(numbers, fn -> 0.0 end),
        extracted: true
      }
    else
      %{
        values: [],
        count: 0,
        # Explicit defaults for empty case
        min: 0.0,
        # Explicit defaults for empty case
        max: 0.0,
        extracted: false
      }
    end
  end
end
