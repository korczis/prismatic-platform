defmodule Sparkline.Core.PlatformCanonicalizationTest do
  use ExUnit.Case, async: true
  alias Sparkline.Core.PlatformLimits

  describe "normalize_platform/1" do
    test "normalizes threads to facebook for strings" do
      assert PlatformLimits.normalize_platform("threads") == "facebook"
    end

    test "normalizes threads to facebook for atoms" do
      assert PlatformLimits.normalize_platform(:threads) == :facebook
    end

    test "keeps facebook as facebook" do
      assert PlatformLimits.normalize_platform("facebook") == "facebook"
      assert PlatformLimits.normalize_platform(:facebook) == :facebook
    end

    test "normalizes twitter to x" do
      assert PlatformLimits.normalize_platform("twitter") == "x"
    end

    test "keeps other platforms unchanged" do
      assert PlatformLimits.normalize_platform("instagram") == "instagram"
      assert PlatformLimits.normalize_platform("linkedin") == "linkedin"
      assert PlatformLimits.normalize_platform("tiktok") == "tiktok"
    end
  end

  describe "backward compatibility" do
    test "threads input returns facebook limits" do
      threads_limits = PlatformLimits.get_limits("threads")
      facebook_limits = PlatformLimits.get_limits("facebook")

      assert threads_limits == facebook_limits
      assert threads_limits != nil
    end

    test "threads character limit returns facebook limit" do
      assert PlatformLimits.get_character_limit("threads") == 63_206

      assert PlatformLimits.get_character_limit("threads") ==
               PlatformLimits.get_character_limit("facebook")
    end

    test "threads is not in list_platforms" do
      platforms = PlatformLimits.list_platforms()
      refute :threads in platforms
      assert :facebook in platforms
    end
  end

  describe "platform aliases" do
    test "threads alias maps to facebook" do
      aliases = PlatformLimits.get_aliases()
      assert aliases["threads"] == :facebook
      assert aliases["facebook"] == :facebook
      assert aliases["fb"] == :facebook
    end
  end
end
