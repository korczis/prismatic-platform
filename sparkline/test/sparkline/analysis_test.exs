defmodule Sparkline.AnalysisTest do
  use Sparkline.DataCase

  alias Sparkline.Analysis
  alias Sparkline.Analysis.{Analysis, Analyzer, EpistemicFramework, WeakSignalDetector}

  describe "Analysis context" do
    test "create_analysis/1 creates an analysis with valid data" do
      attrs = %{
        "workspace_id" => Ecto.UUID.generate(),
        "input_type" => "text",
        "input_content" => "Check out this amazing new product! Limited time offer 🔥",
        "analysis_type" => "lite"
      }

      assert {:ok, analysis} = Analysis.create_analysis(attrs)
      assert analysis.workspace_id == attrs["workspace_id"]
      assert analysis.input_content == attrs["input_content"]
      assert analysis.status == "pending"
      assert analysis.word_count == 9
      assert analysis.character_count == 55
    end

    test "create_analysis/1 validates required fields" do
      assert {:error, changeset} = Analysis.create_analysis(%{})
      assert "can't be blank" in extract_errors(changeset).workspace_id
      assert "can't be blank" in extract_errors(changeset).input_type
    end
  end

  describe "Analyzer" do
    setup do
      analysis = %Analysis{
        id: Ecto.UUID.generate(),
        workspace_id: Ecto.UUID.generate(),
        input_type: "text",
        input_content: "Just launched our new AI-powered analytics platform! 🚀 Early bird discount for the first 100 users. Join the revolution! #AI #StartUp #Innovation",
        analysis_type: "lite",
        input_metadata: %{"platform" => "x"}
      }

      {:ok, analysis: analysis}
    end

    test "analyze_lite/1 performs deterministic analysis", %{analysis: analysis} do
      {:ok, result} = Analyzer.analyze_lite(analysis)

      assert result.mode == "lite"
      assert is_float(result.confidence_score)
      assert result.confidence_score >= 0.0
      assert result.confidence_score <= 1.0
      assert is_map(result.features)
      assert is_list(result.weak_signals)
      assert is_map(result.epistemic)
      assert is_list(result.top_reasons)
    end

    test "analyze_lite/1 detects hashtags and mentions", %{analysis: analysis} do
      {:ok, result} = Analyzer.analyze_lite(analysis)

      assert result.features.hashtags == ["#AI", "#StartUp", "#Innovation"]
      assert result.features.word_count == 21
      assert length(result.features.emojis) == 1
    end
  end

  describe "WeakSignalDetector" do
    test "detects timing signals" do
      content = "Breaking news! This is happening right now!"
      features = %{}

      signals = WeakSignalDetector.detect(content, features)

      timing_signal = Enum.find(signals, & &1.type == :timing)
      assert timing_signal
      assert timing_signal.impact == :positive
      assert timing_signal.confidence >= 0.5
    end

    test "detects emotional signals" do
      content = "This is absolutely incredible and mind-blowing! I'm shocked!"
      features = %{}

      signals = WeakSignalDetector.detect(content, features)

      emotional_signal = Enum.find(signals, & &1.type == :emotional)
      assert emotional_signal
      assert emotional_signal.impact == :positive
    end

    test "detects platform-specific signals" do
      content = "Link in bio for exclusive content!"
      features = %{}

      signals = WeakSignalDetector.detect(content, features)

      platform_signal = Enum.find(signals, & &1.type == :platform)
      assert platform_signal
      assert String.contains?(platform_signal.description, "Instagram")
    end
  end

  describe "EpistemicFramework" do
    test "evaluates content with lite mode" do
      features = %{
        length: 150,
        word_count: 25,
        hashtags: ["#trending", "#viral"],
        engagement_triggers: [:question, :call_to_action]
      }

      weak_signals = [
        %{type: :timing, impact: :positive, confidence: 0.7, description: "Time-sensitive"},
        %{type: :emotional, impact: :positive, confidence: 0.6, description: "High emotion"}
      ]

      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      assert is_float(result.confidence)
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
      assert is_list(result.evidence)
      assert is_map(result.recommendation)
      assert result.signals_strength in [:none, :weak, :moderate, :strong]
    end

    test "calculates uncertainty correctly" do
      features = %{length: 100, word_count: 15, hashtags: []}
      weak_signals = []

      result = EpistemicFramework.evaluate_lite(features, weak_signals)

      assert result.uncertainty >= 0.0
      assert result.uncertainty <= 1.0
    end
  end

  defp extract_errors(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end