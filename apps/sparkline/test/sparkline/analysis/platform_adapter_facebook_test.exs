defmodule Sparkline.Analysis.PlatformAdapterFacebookTest do
  use ExUnit.Case, async: true
  alias Sparkline.Analysis.PlatformAdapter

  setup do
    epistemic_result = %{
      confidence: 0.7,
      signals_strength: :moderate
    }

    {:ok, epistemic_result: epistemic_result}
  end

  describe "threads -> facebook canonicalization" do
    test "threads platform uses facebook optimization", %{epistemic_result: epistemic_result} do
      content = "Test content for social media"

      result = PlatformAdapter.adapt("threads", epistemic_result, content)

      # Should have Facebook-specific suggestions
      # Input preserved
      assert result.platform == "threads"
      suggestions = result.optimization_suggestions

      # Check for Facebook-specific suggestions
      assert Enum.any?(suggestions, &String.contains?(&1, "Facebook"))
    end

    test "facebook platform gets correct suggestions", %{epistemic_result: epistemic_result} do
      content = "Test content for social media"

      result = PlatformAdapter.adapt("facebook", epistemic_result, content)

      assert result.platform == "facebook"
      suggestions = result.optimization_suggestions

      # Should have Facebook-specific suggestions
      assert Enum.any?(suggestions, fn s ->
               String.contains?(s, "Facebook") or
                 String.contains?(s, "1-3pm") or
                 String.contains?(s, "100-500 characters")
             end)
    end

    test "threads and facebook return same limits", %{epistemic_result: epistemic_result} do
      content = "Test content"

      threads_result = PlatformAdapter.adapt("threads", epistemic_result, content)
      facebook_result = PlatformAdapter.adapt("facebook", epistemic_result, content)

      # Limits should be identical
      assert threads_result.limits == facebook_result.limits
      assert threads_result.limits.char_limit == 63_206
    end

    test "facebook best practices are used for threads", %{epistemic_result: epistemic_result} do
      content = "Test content"

      result = PlatformAdapter.adapt("threads", epistemic_result, content)

      # Best practices should be Facebook-specific
      best_practices = result.best_practices

      assert Enum.any?(best_practices, fn practice ->
               String.contains?(practice, "visual content") or
                 String.contains?(practice, "100-500 characters") or
                 String.contains?(practice, "Facebook Live")
             end)
    end

    test "performance prediction works for both platforms", %{epistemic_result: epistemic_result} do
      content = "Test content"

      threads_result = PlatformAdapter.adapt("threads", epistemic_result, content)
      facebook_result = PlatformAdapter.adapt("facebook", epistemic_result, content)

      # Both should have performance predictions
      assert threads_result.predicted_performance.score > 0
      assert facebook_result.predicted_performance.score > 0

      # Performance should be similar (same underlying platform)
      assert abs(
               threads_result.predicted_performance.score -
                 facebook_result.predicted_performance.score
             ) < 0.01
    end
  end

  describe "other platforms unaffected" do
    test "instagram still works correctly", %{epistemic_result: epistemic_result} do
      content = "Test content #photo"

      result = PlatformAdapter.adapt("instagram", epistemic_result, content)

      assert result.platform == "instagram"
      suggestions = result.optimization_suggestions

      # Should have Instagram-specific suggestions
      assert Enum.any?(suggestions, &String.contains?(&1, "hashtag"))
    end

    test "twitter/x still works correctly", %{epistemic_result: epistemic_result} do
      content = "Test tweet content"

      result = PlatformAdapter.adapt("x", epistemic_result, content)

      assert result.platform == "x"
      suggestions = result.optimization_suggestions

      # Should have X-specific suggestions
      assert Enum.any?(suggestions, &String.contains?(&1, "peak hours"))
    end
  end
end
