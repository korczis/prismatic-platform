defmodule Sparkline.Analysis.EmojiInterpreterTest do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.EmojiInterpreter

  describe "detect_emojis/1" do
    test "detects common emojis" do
      content = "Great post! 🔥 Love it 💯"
      emojis = EmojiInterpreter.detect_emojis(content)
      assert "🔥" in emojis
      assert "💯" in emojis
      assert length(emojis) == 2
    end

    test "detects multiple categories of emojis" do
      content = "🚀 Launching soon! ✨ Stay tuned 😊"
      emojis = EmojiInterpreter.detect_emojis(content)
      assert "🚀" in emojis
      assert "✨" in emojis
      assert "😊" in emojis
    end

    test "returns empty list for no emojis" do
      content = "This is plain text without emojis"
      assert EmojiInterpreter.detect_emojis(content) == []
    end

    test "deduplicates repeated emojis" do
      content = "🔥🔥🔥 Fire content! 🔥"
      emojis = EmojiInterpreter.detect_emojis(content)
      assert emojis == ["🔥"]
    end

    test "filters out standalone variation selectors" do
      # This test ensures that U+FE0F and U+FE0E are not counted as separate emojis
      content = "Great job! 😅 and 😂"
      emojis = EmojiInterpreter.detect_emojis(content)

      # Should detect exactly 2 emojis, not include standalone variation selectors
      assert length(emojis) == 2
      assert "😅" in emojis
      assert "😂" in emojis
      # Ensure no standalone variation selectors are included
      refute "\uFE0F" in emojis
      refute "\uFE0E" in emojis
    end
  end

  describe "detect_and_interpret/2" do
    test "returns nil when no emojis detected" do
      content = "Professional business update"
      assert EmojiInterpreter.detect_and_interpret(content) == nil
    end

    test "provides interpretation for content with emojis" do
      content = "Amazing achievement! 🎉 So proud! 💪"
      result = EmojiInterpreter.detect_and_interpret(content)

      assert result.detected == true
      assert result.count == 2
      assert is_float(result.density)
      assert result.effect_summary =~ "emoji"
      assert is_map(result.platform_impact)
    end

    test "calculates emoji density correctly" do
      # 2 emojis, 4 words (Great job team !)
      content = "Great job team! 🎯🏆"
      result = EmojiInterpreter.detect_and_interpret(content)

      assert result.count == 2
      # 2 emojis / 4 words = 0.5
      assert Float.round(result.density, 2) == 0.5
    end

    test "provides platform-specific impact for LinkedIn" do
      content = "Excited to announce! 🎉🎉🎉🎉🎉"
      result = EmojiInterpreter.detect_and_interpret(content, "linkedin")

      assert result.platform_impact["linkedin"] =~ "excessive"
    end

    test "provides platform-specific impact for Instagram" do
      content = "Check this out! ✨📸"
      result = EmojiInterpreter.detect_and_interpret(content, "instagram")

      assert result.platform_impact["instagram"] =~ "Instagram"
    end

    test "provides all platform impacts when no platform specified" do
      content = "Awesome news! 🎉"
      result = EmojiInterpreter.detect_and_interpret(content)

      assert Map.has_key?(result.platform_impact, "linkedin")
      assert Map.has_key?(result.platform_impact, "instagram")
      assert Map.has_key?(result.platform_impact, "x")
      assert Map.has_key?(result.platform_impact, "tiktok")
      assert Map.has_key?(result.platform_impact, "threads")
    end
  end
end
