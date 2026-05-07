defmodule Sparkline.Core.PlatformLimitsTest do
  use ExUnit.Case, async: true

  alias Sparkline.Core.PlatformLimits

  describe "get_limits/1" do
    test "returns limits for known platforms" do
      # Test direct platform atoms
      assert %{characters: 280, images: 4} = PlatformLimits.get_limits(:x)
      assert %{characters: 3000, images: 9} = PlatformLimits.get_limits(:linkedin)
      assert %{characters: 2200, hashtags: 30} = PlatformLimits.get_limits(:instagram)
      assert %{characters: 2200, hashtags: 100} = PlatformLimits.get_limits(:tiktok)
      assert %{characters: 500, images: 4} = PlatformLimits.get_limits(:threads)
    end

    test "handles platform aliases correctly" do
      # Twitter should resolve to X
      x_limits = PlatformLimits.get_limits(:x)
      assert PlatformLimits.get_limits("twitter") == x_limits
      assert PlatformLimits.get_limits("x") == x_limits
      assert PlatformLimits.get_limits("X") == x_limits
      assert PlatformLimits.get_limits("Twitter") == x_limits

      # Facebook aliases
      fb_limits = PlatformLimits.get_limits(:facebook)
      assert PlatformLimits.get_limits("fb") == fb_limits
      assert PlatformLimits.get_limits("Facebook") == fb_limits
    end

    test "returns nil for unknown platforms" do
      assert PlatformLimits.get_limits("unknown") == nil
      assert PlatformLimits.get_limits(:unknown) == nil
    end
  end

  describe "get_character_limit/1" do
    test "returns correct character limits" do
      assert PlatformLimits.get_character_limit(:x) == 280
      assert PlatformLimits.get_character_limit("twitter") == 280
      assert PlatformLimits.get_character_limit(:linkedin) == 3000
      assert PlatformLimits.get_character_limit(:instagram) == 2200
      assert PlatformLimits.get_character_limit(:tiktok) == 2200
      assert PlatformLimits.get_character_limit(:threads) == 500
      assert PlatformLimits.get_character_limit(:facebook) == 63_206
    end

    test "returns 5000 default for unknown platforms" do
      assert PlatformLimits.get_character_limit("unknown") == 5000
      assert PlatformLimits.get_character_limit(:myspace) == 5000
    end
  end

  describe "exceeds_limit?/2" do
    test "correctly checks character limits" do
      short_text = "Hello world"
      long_text = String.duplicate("a", 281)
      very_long_text = String.duplicate("a", 3001)

      # X/Twitter
      refute PlatformLimits.exceeds_limit?(:x, short_text)
      assert PlatformLimits.exceeds_limit?(:x, long_text)
      refute PlatformLimits.exceeds_limit?(:x, String.duplicate("a", 280))

      # LinkedIn
      refute PlatformLimits.exceeds_limit?(:linkedin, long_text)
      assert PlatformLimits.exceeds_limit?(:linkedin, very_long_text)
      refute PlatformLimits.exceeds_limit?(:linkedin, String.duplicate("a", 3000))
    end
  end

  describe "get_optimal_length/1" do
    test "returns optimal length ranges" do
      assert PlatformLimits.get_optimal_length(:x) == {50, 150}
      assert PlatformLimits.get_optimal_length(:linkedin) == {200, 1000}
      assert PlatformLimits.get_optimal_length(:instagram) == {100, 500}
      assert PlatformLimits.get_optimal_length(:tiktok) == {50, 150}
      assert PlatformLimits.get_optimal_length(:threads) == {80, 300}
    end

    test "returns nil for unknown platforms" do
      assert PlatformLimits.get_optimal_length(:unknown) == nil
    end
  end

  describe "is_optimal_length?/2" do
    test "correctly identifies optimal content length" do
      # X optimal: 50-150 chars
      assert PlatformLimits.is_optimal_length?(:x, String.duplicate("a", 100))
      refute PlatformLimits.is_optimal_length?(:x, "short")
      refute PlatformLimits.is_optimal_length?(:x, String.duplicate("a", 200))

      # LinkedIn optimal: 200-1000 chars
      assert PlatformLimits.is_optimal_length?(:linkedin, String.duplicate("a", 500))
      refute PlatformLimits.is_optimal_length?(:linkedin, String.duplicate("a", 50))
      refute PlatformLimits.is_optimal_length?(:linkedin, String.duplicate("a", 1500))
    end
  end

  describe "media_required?/1 and media_recommended?/1" do
    test "correctly identifies media requirements" do
      # Required
      assert PlatformLimits.media_required?(:instagram)
      assert PlatformLimits.media_required?(:tiktok)
      refute PlatformLimits.media_required?(:x)
      refute PlatformLimits.media_required?(:linkedin)

      # Recommended (includes required)
      assert PlatformLimits.media_recommended?(:x)
      assert PlatformLimits.media_recommended?(:threads)
      # Also required
      assert PlatformLimits.media_recommended?(:instagram)
      # Also required
      assert PlatformLimits.media_recommended?(:tiktok)
      # Not explicitly recommended
      refute PlatformLimits.media_recommended?(:linkedin)
    end
  end

  describe "get_formats_to_avoid/1" do
    test "returns format recommendations" do
      x_avoid = PlatformLimits.get_formats_to_avoid(:x)
      assert "excessive hashtags (>3)" in x_avoid
      assert "long unbroken text" in x_avoid

      linkedin_avoid = PlatformLimits.get_formats_to_avoid(:linkedin)
      assert "excessive emojis" in linkedin_avoid
      assert "all caps" in linkedin_avoid
      assert "memes" in linkedin_avoid

      assert PlatformLimits.get_formats_to_avoid(:unknown) == []
    end
  end

  describe "get_verdict/2" do
    test "generates comprehensive platform verdict" do
      content = String.duplicate("a", 100)

      # Test X verdict
      verdict = PlatformLimits.get_verdict(:x, content, has_media: false)
      assert verdict.platform == :x
      assert verdict.character_count == 100
      assert verdict.character_limit == 280
      assert verdict.within_limit == true
      # 100 chars is between 50-150
      assert verdict.optimal_length == true
      assert verdict.media_status == :recommended_missing
      assert "Adding media would boost engagement on this platform" in verdict.recommendations

      # Test with media
      verdict_with_media = PlatformLimits.get_verdict(:x, content, has_media: true)
      assert verdict_with_media.media_status == :present
    end

    test "verdict handles exceeding limits" do
      long_content = String.duplicate("a", 300)
      verdict = PlatformLimits.get_verdict(:x, long_content)

      assert verdict.within_limit == false
      assert verdict.character_count == 300
      assert verdict.character_limit == 280
      assert "Reduce content by 20 characters to fit platform limit" in verdict.recommendations
    end

    test "verdict identifies media requirements" do
      content = "Test content"

      # Instagram requires media
      instagram_verdict = PlatformLimits.get_verdict(:instagram, content, has_media: false)
      assert instagram_verdict.media_status == :required_missing
      assert "Media is REQUIRED for this platform" in instagram_verdict.recommendations

      # TikTok requires video
      tiktok_verdict = PlatformLimits.get_verdict(:tiktok, content, has_media: false)
      assert tiktok_verdict.media_status == :video_required_missing
      assert "Video content is REQUIRED for this platform" in tiktok_verdict.recommendations
    end

    test "verdict provides single consistent result per platform" do
      content = "Sample content for testing"

      # Generate verdict multiple times - should be consistent
      verdict1 = PlatformLimits.get_verdict(:x, content)
      verdict2 = PlatformLimits.get_verdict(:x, content)
      # Alias
      verdict3 = PlatformLimits.get_verdict("twitter", content)

      # All verdicts should be identical
      assert verdict1.character_limit == verdict2.character_limit
      assert verdict2.character_limit == verdict3.character_limit
      assert verdict1.within_limit == verdict2.within_limit == verdict3.within_limit

      # Platform should be normalized
      assert verdict1.platform == :x
      assert verdict2.platform == :x
      assert verdict3.platform == :x
    end

    test "verdict handles unknown platforms gracefully" do
      verdict = PlatformLimits.get_verdict("unknown_platform", "test")

      assert verdict.error == "Unknown platform"
      # Default
      assert verdict.character_limit == 5000
      assert verdict.recommendations == []
    end
  end

  describe "list_platforms/0" do
    test "returns all supported platforms" do
      platforms = PlatformLimits.list_platforms()
      assert :x in platforms
      assert :linkedin in platforms
      assert :instagram in platforms
      assert :tiktok in platforms
      assert :threads in platforms
      assert :facebook in platforms
      assert length(platforms) == 6
    end
  end

  describe "get_aliases/0" do
    test "returns all platform aliases" do
      aliases = PlatformLimits.get_aliases()
      assert aliases["twitter"] == :x
      assert aliases["x"] == :x
      assert aliases["fb"] == :facebook
      assert Map.has_key?(aliases, "linkedin")
      assert Map.has_key?(aliases, "instagram")
    end
  end

  describe "platform limit consistency" do
    test "no contradictory verdicts for same platform" do
      # This test ensures we don't have situations like the production logs
      # where we get both "under limit" and "over limit" for the same platform

      test_cases = [
        {:x, String.duplicate("a", 279), true},
        {:x, String.duplicate("a", 280), true},
        {:x, String.duplicate("a", 281), false},
        {:linkedin, String.duplicate("a", 2999), true},
        {:linkedin, String.duplicate("a", 3000), true},
        {:linkedin, String.duplicate("a", 3001), false},
        {:instagram, String.duplicate("a", 2199), true},
        {:instagram, String.duplicate("a", 2200), true},
        {:instagram, String.duplicate("a", 2201), false}
      ]

      for {platform, content, expected_within} <- test_cases do
        verdict = PlatformLimits.get_verdict(platform, content)

        assert verdict.within_limit == expected_within,
               "Platform #{platform} with #{String.length(content)} chars should be within_limit=#{expected_within}"

        # Also verify via direct function
        exceeds = PlatformLimits.exceeds_limit?(platform, content)
        assert exceeds == !expected_within
      end
    end

    test "aliases always resolve to same limits" do
      # Critical test: twitter and x must have identical limits
      twitter_limit = PlatformLimits.get_character_limit("twitter")
      x_limit = PlatformLimits.get_character_limit(:x)
      x_string_limit = PlatformLimits.get_character_limit("x")

      assert twitter_limit == x_limit
      assert x_limit == x_string_limit
      assert twitter_limit == 280

      # Verdict should be identical
      content = String.duplicate("a", 250)
      twitter_verdict = PlatformLimits.get_verdict("twitter", content)
      x_verdict = PlatformLimits.get_verdict(:x, content)

      # Normalize platform for comparison
      assert twitter_verdict.platform == :x
      assert x_verdict.platform == :x
      assert twitter_verdict.character_limit == x_verdict.character_limit
      assert twitter_verdict.within_limit == x_verdict.within_limit
    end
  end
end
