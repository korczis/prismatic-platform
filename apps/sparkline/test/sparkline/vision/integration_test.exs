defmodule Sparkline.Vision.IntegrationTest do
  use Sparkline.DataCase, async: false

  alias Sparkline.Vision.Analyzer
  alias Sparkline.Vision.AnalysisResult

  import Mox

  setup :verify_on_exit!

  describe "complete vision analysis pipeline" do
    test "analyzes high-quality image successfully" do
      # Mock successful OCR and Vision analysis
      image_url = "https://example.com/high_quality_chart.png"

      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "Market Analysis Q4 2024\nRevenue: $1.2M\nGrowth: 45%",
           confidence: 0.92,
           cost: Decimal.new("0.02")
         }}
      end)

      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: ["bar chart", "upward trend", "professional design"],
             visual_authority_score: 0.85,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.90
           },
           cost: Decimal.new("0.08")
         }}
      end)

      result =
        Analyzer.analyze(image_url,
          base_epistemic_confidence: 0.75,
          provider: Sparkline.Vision.Providers.Mock
        )

      assert {:ok, %AnalysisResult{} = analysis} = result

      # Verify confidence never increases
      assert analysis.confidence.final <= 0.75
      assert analysis.confidence.base == 0.75

      # Verify cost tracking
      assert Decimal.compare(analysis.cost.total, Decimal.new("0.30")) == :lt
      assert Decimal.compare(analysis.cost.ocr, Decimal.new("0.02")) == :eq
      assert Decimal.compare(analysis.cost.vision, Decimal.new("0.08")) == :eq

      # Verify perception results
      assert analysis.perception.ocr_confidence == 0.92
      assert analysis.perception.visual_authority == 0.85
      assert length(analysis.perception.visual_elements) == 3

      # Verify no truth laundering detected
      assert Enum.empty?(analysis.truth_laundering.indicators)
      assert analysis.truth_laundering.authority_gap == 0.0
    end

    test "handles low-quality OCR with hallucination guard" do
      image_url = "https://example.com/low_quality_scan.png"

      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "S0me t3xt w1th 3rr0rs and unc!ear ch@racters",
           # Low confidence
           confidence: 0.42,
           cost: Decimal.new("0.02")
         }}
      end)

      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: ["blurry text", "poor scan quality"],
             visual_authority_score: 0.30,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.25
           },
           cost: Decimal.new("0.08")
         }}
      end)

      result =
        Analyzer.analyze(image_url,
          base_epistemic_confidence: 0.80,
          provider: Sparkline.Vision.Providers.Mock
        )

      assert {:ok, %AnalysisResult{} = analysis} = result

      # Verify low-confidence text is marked
      assert analysis.perception.text =~ "[UNREADABLE]"
      assert analysis.perception.ocr_confidence == 0.42

      # Verify confidence is significantly reduced
      assert analysis.confidence.final < 0.40
      assert analysis.confidence.ocr_penalty > 0.30

      # Verify hallucination guard triggered
      assert analysis.hallucination_guard.triggered == true
      assert analysis.hallucination_guard.confidence_threshold == 0.70
      assert not Enum.empty?(analysis.hallucination_guard.marked_sections)
    end

    test "detects truth laundering in professional graphics" do
      image_url = "https://example.com/misleading_infographic.png"

      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "95% OF EXPERTS AGREE\nBased on our proprietary research",
           confidence: 0.95,
           cost: Decimal.new("0.02")
         }}
      end)

      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: ["professional design", "corporate branding", "data viz"],
             # Very high visual authority
             visual_authority_score: 0.92,
             truth_laundering_indicators: [
               "unsubstantiated statistics",
               "vague expert references",
               "proprietary research claim"
             ],
             data_visualization_quality: 0.88
           },
           cost: Decimal.new("0.08")
         }}
      end)

      result =
        Analyzer.analyze(image_url,
          base_epistemic_confidence: 0.70,
          provider: Sparkline.Vision.Providers.Mock
        )

      assert {:ok, %AnalysisResult{} = analysis} = result

      # Verify truth laundering detection
      assert length(analysis.truth_laundering.indicators) == 3
      assert "unsubstantiated statistics" in analysis.truth_laundering.indicators

      # Verify authority gap is significant
      assert analysis.truth_laundering.authority_gap > 0.20
      assert analysis.truth_laundering.visual_authority == 0.92
      assert analysis.truth_laundering.content_credibility < 0.50

      # Verify confidence is penalized for truth laundering
      assert analysis.confidence.final < 0.45
      assert analysis.confidence.truth_laundering_penalty > 0.15
    end

    test "enforces cost ceiling" do
      image_url = "https://example.com/expensive_analysis.png"

      # Mock expensive OCR that would exceed budget
      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "Some text",
           confidence: 0.85,
           # Near budget limit
           cost: Decimal.new("0.28")
         }}
      end)

      # This should not be called due to budget constraint
      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, 0, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: [],
             visual_authority_score: 0.80,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.75
           },
           cost: Decimal.new("0.15")
         }}
      end)

      result =
        Analyzer.analyze(image_url,
          base_epistemic_confidence: 0.75,
          max_cost: Decimal.new("0.30"),
          provider: Sparkline.Vision.Providers.Mock
        )

      assert {:ok, %AnalysisResult{} = analysis} = result

      # Verify cost ceiling enforcement
      assert Decimal.compare(analysis.cost.total, Decimal.new("0.30")) != :gt
      assert analysis.cost.budget_enforced == true

      # Vision analysis should be skipped
      assert analysis.cost.vision == Decimal.new("0")
      assert analysis.perception.visual_elements == []
    end

    test "integrates with epistemic confidence correctly" do
      image_url = "https://example.com/scientific_chart.png"

      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "Correlation: 0.73\np-value: 0.02\nn=450",
           confidence: 0.88,
           cost: Decimal.new("0.02")
         }}
      end)

      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: ["scatter plot", "trend line", "confidence interval"],
             visual_authority_score: 0.75,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.82
           },
           cost: Decimal.new("0.08")
         }}
      end)

      # Test with different base confidence levels
      for base_confidence <- [0.50, 0.65, 0.80, 0.95] do
        result =
          Analyzer.analyze(image_url,
            base_epistemic_confidence: base_confidence,
            provider: Sparkline.Vision.Providers.Mock
          )

        assert {:ok, %AnalysisResult{} = analysis} = result

        # Epistemic confidence should never increase
        assert analysis.confidence.final <= base_confidence

        # Verify fusion logic
        assert analysis.confidence.base == base_confidence
        assert analysis.confidence.ocr_impact != nil
        assert analysis.confidence.visual_impact != nil

        # Higher base confidence should result in smaller penalties
        if base_confidence > 0.80 do
          assert analysis.confidence.total_penalty < 0.10
        end
      end
    end

    test "handles API errors gracefully" do
      image_url = "https://example.com/error_case.png"

      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:error, %{reason: "API timeout", code: 504}}
      end)

      result =
        Analyzer.analyze(image_url,
          base_epistemic_confidence: 0.75,
          provider: Sparkline.Vision.Providers.Mock
        )

      assert {:error, reason} = result
      assert reason =~ "API timeout"
    end

    test "processes multiple visual elements correctly" do
      image_url = "https://example.com/complex_dashboard.png"

      expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn _url, _opts ->
        {:ok,
         %{
           text: "Dashboard\nMetric A: 125\nMetric B: 87%\nMetric C: $4.5M",
           confidence: 0.91,
           cost: Decimal.new("0.02")
         }}
      end)

      expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn _url, _text, _opts ->
        {:ok,
         %{
           analysis: %{
             visual_elements: [
               "dashboard layout",
               "multiple charts",
               "KPI cards",
               "heat map",
               "time series graph"
             ],
             visual_authority_score: 0.83,
             truth_laundering_indicators: [],
             data_visualization_quality: 0.87
           },
           cost: Decimal.new("0.08")
         }}
      end)

      result =
        Analyzer.analyze(image_url,
          base_epistemic_confidence: 0.72,
          provider: Sparkline.Vision.Providers.Mock
        )

      assert {:ok, %AnalysisResult{} = analysis} = result

      # Verify all visual elements captured
      assert length(analysis.perception.visual_elements) == 5
      assert "dashboard layout" in analysis.perception.visual_elements
      assert "heat map" in analysis.perception.visual_elements

      # Verify perception scoring
      assert analysis.perception.visual_quality == 0.87
      assert analysis.perception.element_count == 5
    end
  end

  describe "provider fallback behavior" do
    test "falls back to alternative provider on primary failure" do
      image_url = "https://example.com/fallback_test.png"

      # Primary provider fails
      expect(Sparkline.Vision.Providers.OpenAI, :analyze, fn _url, _opts ->
        {:error, %{reason: "rate limit exceeded", code: 429}}
      end)

      # Fallback provider succeeds
      expect(Sparkline.Vision.Providers.Anthropic, :analyze, fn _url, _opts ->
        {:ok,
         %{
           text: "Fallback OCR text",
           confidence: 0.80,
           visual_analysis: %{
             elements: ["chart"],
             authority: 0.70
           },
           cost: Decimal.new("0.10")
         }}
      end)

      result =
        Analyzer.analyze(image_url,
          base_epistemic_confidence: 0.75,
          providers: [
            Sparkline.Vision.Providers.OpenAI,
            Sparkline.Vision.Providers.Anthropic
          ]
        )

      assert {:ok, %AnalysisResult{} = analysis} = result
      assert analysis.provider_used == Sparkline.Vision.Providers.Anthropic
      assert analysis.perception.text == "Fallback OCR text"
    end
  end

  describe "concurrent analysis" do
    test "handles multiple concurrent analyses efficiently" do
      urls = for i <- 1..5, do: "https://example.com/chart_#{i}.png"

      # Set up expectations for all URLs
      for url <- urls do
        expect(Sparkline.Vision.Providers.Mock, :ocr_analysis, fn ^url, _opts ->
          {:ok,
           %{
             text: "Chart data for #{url}",
             confidence: 0.85,
             cost: Decimal.new("0.02")
           }}
        end)

        expect(Sparkline.Vision.Providers.Mock, :vision_analysis, fn ^url, _text, _opts ->
          {:ok,
           %{
             analysis: %{
               visual_elements: ["chart"],
               visual_authority_score: 0.75,
               truth_laundering_indicators: [],
               data_visualization_quality: 0.80
             },
             cost: Decimal.new("0.08")
           }}
        end)
      end

      # Analyze all URLs concurrently
      tasks =
        for url <- urls do
          Task.async(fn ->
            Analyzer.analyze(url,
              base_epistemic_confidence: 0.70,
              provider: Sparkline.Vision.Providers.Mock
            )
          end)
        end

      results = Task.await_many(tasks, 5000)

      # Verify all succeeded
      assert Enum.all?(results, fn
               {:ok, %AnalysisResult{}} -> true
               _ -> false
             end)

      # Verify each has unique content
      texts =
        results
        |> Enum.map(fn {:ok, analysis} -> analysis.perception.text end)
        |> Enum.uniq()

      assert length(texts) == 5
    end
  end
end
