defmodule PrismaticTracking.Tracking.DetectorTest do
  @moduledoc """
  Comprehensive tests for PrismaticTracking.Tracking.Detector.

  Tests real tracker detection including domain matching against
  known tracker database, fingerprinting detection, URL parameter
  analysis, and third-party tracker identification.
  """

  use ExUnit.Case, async: true

  alias PrismaticTracking.Tracking.Detector

  describe "scan_for_trackers/2" do
    test "returns {:ok, detection} with expected structure" do
      {:ok, detection} = Detector.scan_for_trackers("session-1", "https://example.com")

      assert Map.has_key?(detection, :session_id)
      assert Map.has_key?(detection, :url)
      assert Map.has_key?(detection, :scanned_at)
      assert Map.has_key?(detection, :detected_trackers)
      assert Map.has_key?(detection, :blocked_trackers)
      assert Map.has_key?(detection, :tracker_categories)
      assert Map.has_key?(detection, :privacy_impact)
      assert Map.has_key?(detection, :privacy_impact_score)
      assert Map.has_key?(detection, :recommendations)
      assert Map.has_key?(detection, :metadata)

      assert detection.session_id == "session-1"
      assert detection.url == "https://example.com"
      assert is_list(detection.detected_trackers)
      assert is_list(detection.blocked_trackers)
      assert is_map(detection.tracker_categories)
      assert detection.privacy_impact_score >= 0.0
      assert detection.privacy_impact_score <= 1.0
    end

    test "detects trackers on known tracker domains" do
      {:ok, detection} = Detector.scan_for_trackers("session-ga", "https://google-analytics.com/collect")

      assert length(detection.detected_trackers) > 0
      tracker_names = Enum.map(detection.detected_trackers, & &1.name)
      assert Enum.any?(tracker_names, fn name -> String.contains?(name, "Google Analytics") end)
    end

    test "detects trackers on Facebook domains" do
      {:ok, detection} = Detector.scan_for_trackers("session-fb", "https://connect.facebook.net/en/sdk.js")

      assert length(detection.detected_trackers) > 0
    end

    test "returns no trackers for clean domains" do
      {:ok, detection} = Detector.scan_for_trackers("session-clean", "https://example.com")

      assert length(detection.detected_trackers) == 0
      assert detection.privacy_impact == :none
      assert detection.privacy_impact_score == 0.0
    end

    test "detects URL tracking parameters" do
      url = "https://example.com/page?utm_source=google&gclid=abc123&fbclid=xyz"
      {:ok, detection} = Detector.scan_for_trackers("session-params", url)

      assert length(detection.detected_trackers) > 0
      names = Enum.map(detection.detected_trackers, & &1.name)
      assert Enum.any?(names, fn name -> String.contains?(name, "UTM") end)
      assert Enum.any?(names, fn name -> String.contains?(name, "Google Click") end)
      assert Enum.any?(names, fn name -> String.contains?(name, "Facebook Click") end)
    end

    test "categorizes trackers correctly" do
      {:ok, detection} = Detector.scan_for_trackers("session-cat", "https://google-analytics.com/ga.js")

      categories = detection.tracker_categories
      assert is_map(categories)
      assert Map.has_key?(categories, :advertising)
      assert Map.has_key?(categories, :analytics)
      assert Map.has_key?(categories, :social_media)
      assert Map.has_key?(categories, :fingerprinting)
    end

    test "returns error for empty URL" do
      assert {:error, :invalid_url} = Detector.scan_for_trackers("session-err", "")
    end

    test "returns error for malformed URL" do
      assert {:error, :malformed_url} = Detector.scan_for_trackers("session-err", "not-a-url")
    end

    test "returns error for URL without scheme" do
      assert {:error, :malformed_url} = Detector.scan_for_trackers("session-err", "example.com")
    end

    test "privacy impact score increases with more trackers" do
      {:ok, clean} = Detector.scan_for_trackers("s1", "https://example.com")
      {:ok, tracked} = Detector.scan_for_trackers("s2", "https://google-analytics.com/collect")

      assert tracked.privacy_impact_score >= clean.privacy_impact_score
    end

    test "generates relevant recommendations" do
      {:ok, detection} = Detector.scan_for_trackers("session-rec", "https://google-analytics.com/ga.js")

      assert is_list(detection.recommendations)
      assert length(detection.recommendations) > 0
    end

    test "metadata includes scan timing" do
      {:ok, detection} = Detector.scan_for_trackers("session-meta", "https://example.com")

      assert Map.has_key?(detection.metadata, :scan_duration_ms)
      assert detection.metadata.scan_duration_ms >= 0
      assert Map.has_key?(detection.metadata, :urls_analyzed)
    end
  end

  describe "scan_for_trackers/3 with context" do
    test "detects trackers from script URLs" do
      context = %{
        script_urls: [
          "https://www.googletagmanager.com/gtag/js",
          "https://connect.facebook.net/en_US/fbevents.js",
          "https://cdn.example.com/app.js"
        ],
        resource_urls: [],
        page_content: ""
      }

      {:ok, detection} = Detector.scan_for_trackers("session-ctx", "https://example.com", context)

      assert length(detection.detected_trackers) >= 2
      names = Enum.map(detection.detected_trackers, & &1.name)
      assert Enum.any?(names, fn n -> String.contains?(n, "Google") end)
      assert Enum.any?(names, fn n -> String.contains?(n, "Facebook") end)
    end

    test "detects fingerprinting patterns in page content" do
      context = %{
        script_urls: [],
        resource_urls: [],
        page_content: """
        var canvas = document.createElement('canvas');
        var ctx = canvas.getContext('2d');
        var data = canvas.toDataURL();
        var gl = canvas.getContext('webgl');
        var ext = gl.getExtension('WEBGL_debug_renderer_info');
        """
      }

      {:ok, detection} = Detector.scan_for_trackers("session-fp", "https://example.com", context)

      assert length(detection.detected_trackers) > 0
      names = Enum.map(detection.detected_trackers, & &1.name)
      assert Enum.any?(names, fn n -> String.contains?(n, "Fingerprinting") end)
    end
  end

  describe "detect_fingerprinting/2" do
    test "detects fingerprinting on known FP domains" do
      {:ok, result} = Detector.detect_fingerprinting("session-fpd", "https://fingerprintjs.com/demo")

      assert result.fingerprinting_detected == true
      assert result.risk_level in [:high, :critical]
      assert length(result.techniques) > 0
    end

    test "returns no fingerprinting for clean domains" do
      {:ok, result} = Detector.detect_fingerprinting("session-nfp", "https://example.com")

      assert result.fingerprinting_detected == false
      assert result.risk_level == :low
      assert result.techniques == []
    end

    test "includes scan timing metadata" do
      {:ok, result} = Detector.detect_fingerprinting("session-fpm", "https://example.com")

      assert Map.has_key?(result.metadata, :scan_duration_ms)
    end
  end

  describe "detect_fingerprinting_in_content/3" do
    test "detects canvas fingerprinting patterns" do
      content = "var data = canvas.toDataURL(); var img = ctx.getImageData(0, 0, 100, 100);"

      {:ok, result} = Detector.detect_fingerprinting_in_content("s1", "https://example.com", content)

      assert result.fingerprinting_detected == true
      categories = Enum.map(result.techniques, & &1.category)
      assert "Canvas Fingerprinting" in categories
    end

    test "detects WebGL fingerprinting patterns" do
      content = "gl.getExtension('WEBGL_debug_renderer_info');"

      {:ok, result} = Detector.detect_fingerprinting_in_content("s2", "https://example.com", content)

      assert result.fingerprinting_detected == true
    end

    test "detects audio fingerprinting patterns" do
      content = "var ctx = new AudioContext(); var osc = ctx.createOscillator();"

      {:ok, result} = Detector.detect_fingerprinting_in_content("s3", "https://example.com", content)

      assert result.fingerprinting_detected == true
    end

    test "returns clean for content without fingerprinting" do
      content = "console.log('hello world'); document.getElementById('app');"

      {:ok, result} = Detector.detect_fingerprinting_in_content("s4", "https://example.com", content)

      assert result.fingerprinting_detected == false
      assert result.techniques == []
    end
  end

  describe "identify_third_party_trackers/2" do
    test "identifies known tracker domains from list" do
      domains = [
        "google-analytics.com",
        "example.com",
        "facebook.net",
        "hotjar.com",
        "my-cdn.com"
      ]

      {:ok, result} = Detector.identify_third_party_trackers("session-tp", domains)

      assert result.tracker_count >= 3
      assert length(result.third_party_trackers) >= 3
      assert result.analyzed_domain_count == 5
    end

    test "returns zero trackers for clean domains" do
      domains = ["example.com", "mysite.org", "cdn.mysite.org"]

      {:ok, result} = Detector.identify_third_party_trackers("session-clean", domains)

      assert result.tracker_count == 0
      assert result.third_party_trackers == []
    end

    test "categorizes identified trackers" do
      domains = ["google-analytics.com", "hotjar.com", "connect.facebook.net"]

      {:ok, result} = Detector.identify_third_party_trackers("session-cats", domains)

      categories = result.tracker_categories
      assert is_map(categories)

      # At least some categories should have entries
      total = Enum.reduce(categories, 0, fn {_cat, items}, acc -> acc + length(items) end)
      assert total > 0
    end

    test "calculates privacy impact score" do
      domains = ["google-analytics.com", "doubleclick.net", "facebook.net", "hotjar.com"]

      {:ok, result} = Detector.identify_third_party_trackers("session-impact", domains)

      assert result.privacy_impact_score > 0.0
      assert result.privacy_impact_score <= 1.0
    end

    test "handles empty domain list" do
      {:ok, result} = Detector.identify_third_party_trackers("session-empty", [])

      assert result.tracker_count == 0
      assert result.privacy_impact_score == 0.0
    end
  end

  describe "get_tracker_database/0" do
    test "returns tracker database with expected categories" do
      db = Detector.get_tracker_database()

      assert Map.has_key?(db, :advertising)
      assert Map.has_key?(db, :analytics)
      assert Map.has_key?(db, :social_media)
      assert Map.has_key?(db, :fingerprinting)
      assert Map.has_key?(db, :session_replay)

      # Each category should have entries
      for {_cat, entries} <- db do
        assert length(entries) > 0

        for {domain, name, severity} <- entries do
          assert is_binary(domain)
          assert is_binary(name)
          assert severity in [:low, :medium, :high, :critical]
        end
      end
    end
  end

  describe "get_fingerprinting_patterns/0" do
    test "returns list of known fingerprinting patterns" do
      patterns = Detector.get_fingerprinting_patterns()

      assert is_list(patterns)
      assert length(patterns) > 0

      for pattern <- patterns do
        assert is_binary(pattern)
      end

      # Verify key patterns are present
      assert "canvas.toDataURL" in patterns
      assert "WEBGL_debug_renderer_info" in patterns
      assert "AudioContext" in patterns
    end
  end
end
