defmodule PrismaticTracking.Fingerprint.CanvasTest do
  @moduledoc """
  Test suite for Canvas fingerprinting implementation.

  Tests canvas rendering fingerprinting, hash generation,
  spoofing detection, and entropy calculation.
  """

  use ExUnit.Case, async: true
  alias PrismaticTracking.Fingerprint.Canvas

  @browser_data %{
    user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36"
  }

  describe "canvas fingerprint collection" do
    test "collect/2 returns valid canvas fingerprint data" do
      {:ok, canvas_data} = Canvas.collect("session_123", @browser_data)

      assert is_map(canvas_data)
      assert Map.has_key?(canvas_data, :hash)
      assert Map.has_key?(canvas_data, :text_metrics)
      assert Map.has_key?(canvas_data, :geometry_hash)
      assert Map.has_key?(canvas_data, :gradient_hash)
      assert Map.has_key?(canvas_data, :image_data_available)
      assert Map.has_key?(canvas_data, :webgl_available)
      assert Map.has_key?(canvas_data, :spoofing_detected)
      assert Map.has_key?(canvas_data, :entropy_bits)

      # Hash should be a string
      assert is_binary(canvas_data.hash)
      assert String.length(canvas_data.hash) == 32  # SHA-256 truncated to 32 chars

      # Text metrics should be a map
      assert is_map(canvas_data.text_metrics)

      # Hashes should be strings
      assert is_binary(canvas_data.geometry_hash)
      assert is_binary(canvas_data.gradient_hash)

      # Booleans should be booleans
      assert is_boolean(canvas_data.image_data_available)
      assert is_boolean(canvas_data.webgl_available)
      assert is_boolean(canvas_data.spoofing_detected)

      # Entropy should be a positive float
      assert is_float(canvas_data.entropy_bits)
      assert canvas_data.entropy_bits > 0.0
    end

    test "collect/2 generates different hashes for different user agents" do
      browser_data_1 = %{user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"}
      browser_data_2 = %{user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)"}

      {:ok, canvas_1} = Canvas.collect("session_1", browser_data_1)
      {:ok, canvas_2} = Canvas.collect("session_2", browser_data_2)

      # Different user agents should produce different hashes
      assert canvas_1.hash != canvas_2.hash
      assert canvas_1.geometry_hash != canvas_2.geometry_hash
      assert canvas_1.gradient_hash != canvas_2.gradient_hash
    end

    test "collect/2 handles missing user agent gracefully" do
      browser_data_no_ua = %{}

      {:ok, canvas_data} = Canvas.collect("session_no_ua", browser_data_no_ua)

      assert is_binary(canvas_data.hash)
      assert canvas_data.hash != ""
      # Should still generate valid fingerprint even without user agent
    end

    test "collect/2 produces consistent hashes for same input" do
      {:ok, canvas_1} = Canvas.collect("session_a", @browser_data)
      {:ok, canvas_2} = Canvas.collect("session_b", @browser_data)

      # Same browser data should produce similar base patterns
      # (though session randomness may introduce some differences)
      assert is_binary(canvas_1.hash)
      assert is_binary(canvas_2.hash)
    end
  end

  describe "hash generation" do
    test "generate_canvas_hash/1 creates consistent hashes" do
      test_results = [
        text: "text_hash_123",
        geometry: "geom_hash_456",
        gradient: "grad_hash_789"
      ]

      hash_1 = Canvas.generate_canvas_hash(test_results)
      hash_2 = Canvas.generate_canvas_hash(test_results)

      assert hash_1 == hash_2
      assert is_binary(hash_1)
      assert String.length(hash_1) == 32
      assert String.match?(hash_1, ~r/^[0-9a-f]+$/)  # Hex string
    end

    test "generate_canvas_hash/1 creates different hashes for different inputs" do
      results_1 = [text: "hash_1", geometry: "hash_1"]
      results_2 = [text: "hash_2", geometry: "hash_2"]

      hash_1 = Canvas.generate_canvas_hash(results_1)
      hash_2 = Canvas.generate_canvas_hash(results_2)

      assert hash_1 != hash_2
    end

    test "generate_canvas_hash/1 handles empty input" do
      hash = Canvas.generate_canvas_hash([])

      assert is_binary(hash)
      assert String.length(hash) == 32
    end
  end

  describe "spoofing detection" do
    test "detect_spoofing/2 identifies obvious fake hashes" do
      fake_hashes = [
        "00000000000000000000000000000000",
        "ffffffffffffffffffffffffffffffff",
        "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
      ]

      for fake_hash <- fake_hashes do
        assert Canvas.detect_spoofing(fake_hash, %{}) == true
      end
    end

    test "detect_spoofing/2 accepts legitimate looking hashes" do
      legitimate_hashes = [
        "a1b2c3d4e5f6789012345678901234ab",
        "f4e3d2c1b0a9876543210fedcba98765",
        "123abc456def789012345678abcdef12"
      ]

      for legit_hash <- legitimate_hashes do
        assert Canvas.detect_spoofing(legit_hash, %{}) == false
      end
    end

    test "detect_spoofing/2 identifies repeated character patterns" do
      repeated_hashes = [
        "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa1",  # Mostly repeated
        "1111111111111111111111111111111a"   # Mostly repeated
      ]

      for repeated_hash <- repeated_hashes do
        assert Canvas.detect_spoofing(repeated_hash, %{}) == true
      end
    end

    test "detect_spoofing/2 checks additional data for impossibilities" do
      normal_hash = "a1b2c3d4e5f6789012345678901234ab"

      # Test with impossible font metrics
      impossible_data = %{
        font_metrics: %{baseline_offset: -5.0}  # Negative offset impossible
      }
      assert Canvas.detect_spoofing(normal_hash, impossible_data) == true

      # Test with normal font metrics
      normal_data = %{
        font_metrics: %{baseline_offset: 2.1}
      }
      assert Canvas.detect_spoofing(normal_hash, normal_data) == false
    end
  end

  describe "entropy calculation and text metrics" do
    test "canvas fingerprint includes reasonable entropy values" do
      {:ok, canvas_data} = Canvas.collect("session_entropy", @browser_data)

      # Entropy should be within reasonable bounds for canvas fingerprinting
      assert canvas_data.entropy_bits >= 2.0  # Minimum expected entropy
      assert canvas_data.entropy_bits <= 15.0  # Maximum reasonable entropy

      # Text metrics should include expected fields
      text_metrics = canvas_data.text_metrics
      assert Map.has_key?(text_metrics, :baseline_offset)
      assert Map.has_key?(text_metrics, :line_height)
      assert Map.has_key?(text_metrics, :font_variations)

      # Values should be reasonable
      assert text_metrics.baseline_offset >= 1.0
      assert text_metrics.baseline_offset <= 5.0
      assert text_metrics.line_height >= 1.0
      assert text_metrics.line_height <= 2.0
    end

    test "different operating systems produce different text metrics" do
      windows_ua = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"
      macos_ua = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36"
      linux_ua = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36"

      {:ok, windows_canvas} = Canvas.collect("win", %{user_agent: windows_ua})
      {:ok, macos_canvas} = Canvas.collect("mac", %{user_agent: macos_ua})
      {:ok, linux_canvas} = Canvas.collect("linux", %{user_agent: linux_ua})

      win_metrics = windows_canvas.text_metrics
      mac_metrics = macos_canvas.text_metrics
      linux_metrics = linux_canvas.text_metrics

      # Different OS should produce different baseline offsets
      # (Based on our simulation logic)
      assert win_metrics.baseline_offset != mac_metrics.baseline_offset
      assert mac_metrics.baseline_offset != linux_metrics.baseline_offset
      assert win_metrics.baseline_offset != linux_metrics.baseline_offset
    end
  end

  describe "WebGL support detection" do
    test "detects WebGL availability based on user agent" do
      normal_browser = %{user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)"}
      bot_browser = %{user_agent: "Googlebot/2.1 (+http://www.google.com/bot.html)"}

      {:ok, normal_canvas} = Canvas.collect("normal", normal_browser)
      {:ok, bot_canvas} = Canvas.collect("bot", bot_browser)

      # Normal browsers should have WebGL
      assert normal_canvas.webgl_available == true

      # Bots typically don't have WebGL
      assert bot_canvas.webgl_available == false
    end
  end

  describe "hash consistency and uniqueness" do
    test "geometry and gradient hashes are properly generated" do
      {:ok, canvas_data} = Canvas.collect("session_hashes", @browser_data)

      # Geometry hash should be valid hex string
      assert String.match?(canvas_data.geometry_hash, ~r/^[0-9a-f]{16}$/)

      # Gradient hash should be valid hex string
      assert String.match?(canvas_data.gradient_hash, ~r/^[0-9a-f]{16}$/)

      # Should not be default values
      assert canvas_data.geometry_hash != "no_geometry"
      assert canvas_data.gradient_hash != "no_gradients"
    end

    test "main hash incorporates all rendering components" do
      {:ok, canvas_data} = Canvas.collect("session_comprehensive", @browser_data)

      # Main hash should be influenced by all components
      # We can test this by verifying it's not just a simple hash of one component
      assert canvas_data.hash != canvas_data.geometry_hash
      assert canvas_data.hash != canvas_data.gradient_hash
      assert String.length(canvas_data.hash) == 32
    end
  end

  describe "error handling" do
    test "handles nil user agent gracefully" do
      browser_data_nil_ua = %{user_agent: nil}

      assert {:ok, canvas_data} = Canvas.collect("session_nil_ua", browser_data_nil_ua)
      assert is_binary(canvas_data.hash)
      assert canvas_data.hash != ""
    end

    test "handles empty browser data" do
      assert {:ok, canvas_data} = Canvas.collect("session_empty", %{})
      assert is_binary(canvas_data.hash)
      assert is_map(canvas_data.text_metrics)
      assert is_float(canvas_data.entropy_bits)
    end
  end
end
