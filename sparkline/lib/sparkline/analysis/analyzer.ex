defmodule Sparkline.Analysis.Analyzer do
  @moduledoc """
  Core epistemic analysis engine for SPARKLINE.
  Implements Lite (deterministic) and Pro (AI-powered) analysis modes.
  """

  alias Sparkline.Analysis.{
    Analysis,
    PlatformAdapter,
    WeakSignalDetector,
    EpistemicFramework,
    ClaudeIntegration,
    CoreContract,
    CoreEngine
  }

  require Logger

  @lite_mode_timeout 100  # 100ms for Lite mode

  @doc """
  Analyzes content using the appropriate mode (lite/pro/auto).
  """
  def analyze(%Analysis{} = analysis) do
    start_time = System.monotonic_time(:millisecond)

    try do
      result =
        case analysis.analysis_type do
          "lite" -> analyze_lite(analysis)
          "core" -> analyze_core(analysis)
          "pro" -> analyze_pro(analysis)
          "auto" -> analyze_auto(analysis)
        end

      processing_time = System.monotonic_time(:millisecond) - start_time

      case result do
        {:ok, analysis_result} ->
          {:ok, Map.put(analysis_result, :processing_time_ms, processing_time)}

        error ->
          error
      end
    catch
      kind, reason ->
        Logger.error("Analysis failed: #{inspect({kind, reason})}")
        {:error, "Analysis failed: #{inspect(reason)}"}
    end
  end

  @doc """
  Lite mode: Deterministic analysis with <100ms response time.
  """
  def analyze_lite(%Analysis{} = analysis) do
    Task.async(fn ->
      # Extract basic features
      features = extract_features(analysis.input_content)

      # Detect weak signals
      weak_signals = WeakSignalDetector.detect(analysis.input_content, features)

      # Apply epistemic framework
      epistemic_result = EpistemicFramework.evaluate_lite(features, weak_signals)

      # Generate platform-specific recommendations
      platform_recommendations =
        case analysis.input_metadata["platform"] do
          nil -> %{}
          platform -> PlatformAdapter.adapt(platform, epistemic_result, analysis.input_content)
        end

      # Build final result
      %{
        mode: "lite",
        features: features,
        weak_signals: weak_signals,
        epistemic: epistemic_result,
        recommendations: platform_recommendations,
        confidence_score: epistemic_result.confidence,
        top_reasons: Enum.take(epistemic_result.evidence, 3)
      }
    end)
    |> Task.await(@lite_mode_timeout)
    |> wrap_result()
  rescue
    _ ->
      # Timeout or error, return basic analysis
      {:ok, %{
        mode: "lite",
        error: "Analysis timeout",
        fallback: true,
        confidence_score: 0.3,
        top_reasons: ["Content analyzed with basic heuristics"]
      }}
  end

  @doc """
  Core mode: Deterministic advanced analysis with Monte Carlo simulations.
  """
  def analyze_core(%Analysis{} = analysis) do
    # Build CORE input from analysis
    core_input = %CoreContract.CoreAnalysisInput{
      content: analysis.input_content || "",
      platform: analysis.input_metadata["platform"] || "x",
      analysis_type: "core",
      deterministic_seed: generate_deterministic_seed(analysis),
      target_audience: analysis.input_metadata["target_audience"] || "general",
      content_goal: analysis.input_metadata["content_goal"] || "engagement",
      simulation_iterations: analysis.input_metadata["simulation_iterations"] || 1000,
      counterfactual_depth: analysis.input_metadata["counterfactual_depth"] || 2,
      audience_archetypes: analysis.input_metadata["audience_archetypes"] || [],
      platform_priorities: analysis.input_metadata["platform_priorities"] || %{},
      time_constraints: analysis.input_metadata["time_constraints"] || %{},
      workspace_id: analysis.workspace_id,
      input_metadata: analysis.input_metadata
    }

    # Validate input
    case CoreContract.validate_input(Map.from_struct(core_input)) do
      {:ok, validated_input} ->
        # Extract features (reuse from LITE)
        features = extract_features(analysis.input_content)

        # Detect weak signals
        weak_signals = WeakSignalDetector.detect(analysis.input_content, features)

        # Run CORE engine with timeout
        task = Task.async(fn ->
          CoreEngine.analyze(validated_input, features, weak_signals)
        end)

        try do
          result = Task.await(task, 8000)  # 8 second timeout for CORE mode
          {:ok, result}
        catch
          :exit, {:timeout, _} ->
            {:error, "CORE analysis timeout (8s limit)"}
        end

      {:error, validation_errors} ->
        {:error, "Invalid CORE input: #{inspect(validation_errors)}"}
    end
  rescue
    error ->
      Logger.error("CORE analysis failed: #{Exception.message(error)}")
      # Fallback to LITE mode
      analyze_lite(analysis)
  end

  @doc """
  Pro mode: AI-powered analysis with Claude integration.
  """
  def analyze_pro(%Analysis{} = analysis) do
    # Try Claude first, fallback to Lite on failure
    case ClaudeIntegration.analyze(analysis) do
      {:ok, claude_result} ->
        # Enhance with epistemic framework
        features = extract_features(analysis.input_content)
        weak_signals = WeakSignalDetector.detect(analysis.input_content, features)
        epistemic_result = EpistemicFramework.evaluate_pro(features, weak_signals, claude_result)

        # Get platform-specific adaptations
        platform_recommendations =
          case analysis.input_metadata["platform"] do
            nil -> %{}
            platform ->
              PlatformAdapter.adapt(platform, epistemic_result, analysis.input_content)
          end

        {:ok, %{
          mode: "pro",
          ai_insights: claude_result,
          features: features,
          weak_signals: weak_signals,
          epistemic: epistemic_result,
          recommendations: platform_recommendations,
          confidence_score: epistemic_result.confidence,
          top_reasons: epistemic_result.top_evidence
        }}

      {:error, _reason} ->
        # Fallback to Lite mode
        Logger.warning("Claude integration failed, falling back to Lite mode")
        analyze_lite(analysis)
    end
  end

  @doc """
  Auto mode: Selects optimal mode based on content characteristics.
  """
  def analyze_auto(%Analysis{} = analysis) do
    content_length = String.length(analysis.input_content || "")
    has_image = analysis.input_type == "image"

    # Decision logic for mode selection
    cond do
      # Use Pro for complex content
      content_length > 500 or has_image ->
        analyze_pro(analysis)

      # Use Lite for simple text
      true ->
        analyze_lite(analysis)
    end
  end

  # Private helper functions

  defp extract_features(nil), do: %{}

  defp extract_features(content) do
    %{
      length: String.length(content),
      word_count: length(String.split(content)),
      sentences: length(String.split(content, ~r/[.!?]/)),
      hashtags: extract_hashtags(content),
      mentions: extract_mentions(content),
      urls: extract_urls(content),
      emojis: extract_emojis(content),
      sentiment_indicators: extract_sentiment_indicators(content),
      engagement_triggers: detect_engagement_triggers(content)
    }
  end

  defp extract_hashtags(content) do
    ~r/#\w+/
    |> Regex.scan(content)
    |> List.flatten()
  end

  defp extract_mentions(content) do
    ~r/@\w+/
    |> Regex.scan(content)
    |> List.flatten()
  end

  defp extract_urls(content) do
    ~r/https?:\/\/[^\s]+/
    |> Regex.scan(content)
    |> List.flatten()
  end

  defp extract_emojis(content) do
    # Simple emoji detection using codepoint ranges
    content
    |> String.codepoints()
    |> Enum.filter(fn char ->
      case String.to_charlist(char) do
        [cp] when cp >= 0x1F600 and cp <= 0x1F64F -> true  # Emoticons
        [cp] when cp >= 0x1F300 and cp <= 0x1F5FF -> true  # Misc symbols
        [cp] when cp >= 0x1F680 and cp <= 0x1F6FF -> true  # Transport
        [cp] when cp >= 0x2600 and cp <= 0x26FF -> true    # Misc symbols
        _ -> false
      end
    end)
  end

  defp extract_sentiment_indicators(content) do
    positive_words = ~w(amazing great excellent love awesome fantastic wonderful best)
    negative_words = ~w(terrible awful bad hate worst horrible disappointing poor)

    content_lower = String.downcase(content)

    %{
      positive_count: Enum.count(positive_words, &String.contains?(content_lower, &1)),
      negative_count: Enum.count(negative_words, &String.contains?(content_lower, &1))
    }
  end

  defp detect_engagement_triggers(content) do
    triggers = %{
      question: String.contains?(content, "?"),
      call_to_action: Regex.match?(~r/\b(click|tap|swipe|comment|share|follow|subscribe|buy|get)\b/i, content),
      urgency: Regex.match?(~r/\b(now|today|limited|hurry|fast|quick|last chance)\b/i, content),
      social_proof: Regex.match?(~r/\b(everyone|trending|viral|million|thousand)\b/i, content)
    }

    Enum.filter(triggers, fn {_key, value} -> value end)
    |> Enum.map(fn {key, _} -> key end)
  end

  defp wrap_result(result) do
    {:ok, result}
  rescue
    error -> {:error, Exception.message(error)}
  end

  defp generate_deterministic_seed(%Analysis{} = analysis) do
    # Generate a deterministic seed from analysis ID and content
    # This ensures same analysis always gets same seed
    content_hash = :erlang.phash2(analysis.input_content || "")
    id_hash = :erlang.phash2(analysis.id || "")

    # Combine hashes to create seed
    rem(content_hash + id_hash, 2_147_483_647)
  end
end