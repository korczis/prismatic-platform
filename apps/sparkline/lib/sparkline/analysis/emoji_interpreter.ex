defmodule Sparkline.Analysis.EmojiInterpreter do
  @moduledoc """
  Emoji detection and interpretation for analysis results.
  Provides context-aware interpretation without affecting core scoring logic.
  """

  @doc """
  Detects emoji presence and generates interpretive signal.
  Returns nil if no emojis detected (to avoid output noise).
  """
  def detect_and_interpret(content, platform \\ nil) when is_binary(content) do
    emojis = detect_emojis(content)

    if Enum.empty?(emojis) do
      nil
    else
      generate_emoji_signal(emojis, content, platform)
    end
  end

  @doc """
  Detects emojis in content using Unicode ranges.
  """
  def detect_emojis(content) when is_binary(content) do
    content
    |> String.graphemes()
    |> Enum.filter(&is_emoji_grapheme?/1)
    |> Enum.uniq()
  end

  defp is_emoji_grapheme?(grapheme) do
    # Filter out standalone variation selectors
    if grapheme in ["\uFE0F", "\uFE0E"] do
      false
    else
      is_emoji?(grapheme)
    end
  end

  defp is_emoji?(char) do
    case String.to_charlist(char) do
      # Emoticons & faces (😀-😷)
      [cp] when cp >= 0x1F600 and cp <= 0x1F64F -> true
      # Miscellaneous Symbols (☀️-🏿)
      [cp] when cp >= 0x1F300 and cp <= 0x1F5FF -> true
      # Transport & Map (🚀-🛿)
      [cp] when cp >= 0x1F680 and cp <= 0x1F6FF -> true
      # Supplemental Symbols (🤐-🧿)
      [cp] when cp >= 0x1F900 and cp <= 0x1F9FF -> true
      # Symbols & Pictographs (🌀-🏳)
      [cp] when cp >= 0x1F300 and cp <= 0x1F3FF -> true
      # Dingbats (✀-➿)
      [cp] when cp >= 0x2700 and cp <= 0x27BF -> true
      # Miscellaneous Symbols (☀-⛿)
      [cp] when cp >= 0x2600 and cp <= 0x26FF -> true
      # Arrows (←-⇿)
      [cp] when cp >= 0x2190 and cp <= 0x21FF -> true
      # Basic emoji components
      [cp] when cp >= 0x200D and cp <= 0x200F -> true
      # Variation selectors
      [cp] when cp >= 0xFE0F and cp <= 0xFE0F -> true
      _ -> false
    end
  end

  defp generate_emoji_signal(emojis, content, platform) do
    emoji_count = Enum.count(emojis)
    word_count = Enum.count(String.split(content))
    emoji_density = emoji_count / max(word_count, 1)

    %{
      detected: true,
      count: emoji_count,
      density: Float.round(emoji_density, 3),
      # Show first 5 unique emojis
      emojis: Enum.take(emojis, 5),
      effect_summary: generate_effect_summary(emoji_count, emoji_density),
      platform_impact: generate_platform_impact(emoji_count, emoji_density, platform)
    }
  end

  defp generate_effect_summary(count, density) do
    cond do
      density > 0.15 ->
        "High emoji density (#{format_percentage(density * 100)}) - strong emotional signaling, may polarize engagement"

      count > 5 ->
        "Multiple emojis detected (#{count}) - enhances visual appeal and emotional resonance"

      count > 2 ->
        "Moderate emoji usage - positive for engagement and relatability"

      count > 0 ->
        "Light emoji usage - adds subtle emotional context"

      true ->
        "No emojis detected"
    end
  end

  defp generate_platform_impact(count, density, platform) do
    base_impacts = %{
      "linkedin" => generate_linkedin_impact(count, density),
      "instagram" => generate_instagram_impact(count, density),
      "x" => generate_x_impact(count, density),
      "tiktok" => generate_tiktok_impact(count, density),
      # threads is canonicalized to facebook, keeping for backward compatibility
      "threads" => generate_facebook_impact(count, density),
      "facebook" => generate_facebook_impact(count, density)
    }

    # Return specific platform impact if specified, otherwise all
    if platform && Map.has_key?(base_impacts, platform) do
      %{platform => base_impacts[platform]}
    else
      base_impacts
    end
  end

  defp generate_linkedin_impact(count, density) do
    cond do
      density > 0.1 ->
        "Potentially excessive for professional context - consider reducing to 1-2 strategic emojis"

      count > 3 ->
        "May detract from professional credibility - use sparingly"

      count > 0 ->
        "Acceptable if used strategically to highlight key points"

      true ->
        "Consider adding 1-2 professional emojis for visual breaks"
    end
  end

  defp generate_instagram_impact(count, _density) do
    cond do
      count >= 3 ->
        "Excellent for Instagram engagement - emojis enhance visual storytelling"

      count > 0 ->
        "Good emoji usage - consider adding more for Instagram's visual culture"

      true ->
        "Missing emojis - Instagram content performs better with emotional signals"
    end
  end

  defp generate_x_impact(count, density) do
    cond do
      density > 0.2 ->
        "High density may reduce readability in feed - optimize placement"

      count in 1..3 ->
        "Optimal emoji count for X engagement"

      count > 3 ->
        "Consider reducing for better text-to-emoji balance"

      true ->
        "Adding 1-2 emojis could boost engagement by ~10-15%"
    end
  end

  defp generate_tiktok_impact(count, _density) do
    cond do
      count >= 2 ->
        "Perfect for TikTok's expressive culture"

      count > 0 ->
        "Good start - TikTok users respond well to emoji-rich content"

      true ->
        "Add emojis to match TikTok's high-energy communication style"
    end
  end

  # DEPRECATED: threads is canonicalized to facebook
  # This function is kept for backward compatibility but no longer used
  # defp generate_threads_impact(count, density) do
  #   generate_facebook_impact(count, density)
  # end

  defp generate_facebook_impact(count, density) do
    cond do
      density > 0.15 ->
        "May feel forced - Facebook favors authentic expression"

      count in 1..3 ->
        "Balanced emoji use for Facebook community"

      count > 3 ->
        "Consider reducing for more conversational tone"

      true ->
        "Optional - Facebook values substance over decoration"
    end
  end

  defp format_percentage(value) when is_float(value) do
    "#{Float.round(value, 1)}%"
  end

  defp format_percentage(value), do: "#{value}%"
end
