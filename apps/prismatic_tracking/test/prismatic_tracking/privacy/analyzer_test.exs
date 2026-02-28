defmodule PrismaticTracking.Privacy.AnalyzerTest do
  @moduledoc """
  Comprehensive tests for PrismaticTracking.Privacy.Analyzer.

  Tests real privacy analysis including score calculation from session data,
  VPN leak detection, DNS leak testing, cookie analysis, fingerprinting
  resistance, confidence scoring, and recommendation generation.
  """

  use ExUnit.Case, async: true

  alias PrismaticTracking.Privacy.Analyzer

  # --- Test Data Fixtures ---

  defp minimal_session_data, do: %{}

  defp high_privacy_session_data do
    %{
      browser_data: %{
        user_agent: "Mozilla/5.0 Brave",
        vpn_detected: true,
        secure_dns: true,
        doh_enabled: true,
        fingerprint_protection: :strict,
        cookie_policy: :block_third_party,
        do_not_track: true,
        privacy_extensions: ["uBlock Origin", "Privacy Badger", "NoScript"],
        security_extensions: ["HTTPS Everywhere"],
        headers: %{"x-forwarded-for" => "10.0.0.1"},
        ip_type: :vpn,
        webrtc_leak: false,
        dns_leak: false,
        ip_address: "10.0.0.1",
        dns_servers: ["1.1.1.1", "1.0.0.1"]
      },
      tracking_detection: %{
        detected_trackers: [],
        blocked_trackers: [%{name: "GA", domain: "google-analytics.com"}, %{name: "FB", domain: "facebook.net"}]
      },
      fingerprint_analysis: %{
        canvas_blocked: true,
        webgl_blocked: true,
        audio_context_blocked: true,
        font_enumeration_blocked: true,
        screen_resolution_randomized: true,
        fingerprint_scripts: [],
        fingerprint_scripts_blocked: ["fingerprintjs.com"]
      },
      cookie_analysis: %{
        total_count: 3,
        third_party_count: 0,
        tracking_cookies: [],
        session_count: 2,
        persistent_count: 1,
        samesite_strict_count: 2,
        samesite_lax_count: 1,
        samesite_none_count: 0
      }
    }
  end

  defp low_privacy_session_data do
    %{
      browser_data: %{
        user_agent: "Mozilla/5.0 Chrome",
        vpn_detected: false,
        secure_dns: false,
        fingerprint_protection: :none,
        cookie_policy: :standard,
        do_not_track: false,
        privacy_extensions: [],
        security_extensions: [],
        webrtc_leak: true,
        dns_leak: true,
        ip_address: "203.0.113.1",
        real_ip: "198.51.100.1",
        headers: %{}
      },
      tracking_detection: %{
        detected_trackers: [
          %{name: "GA", domain: "google-analytics.com"},
          %{name: "FB", domain: "facebook.net"},
          %{name: "Hotjar", domain: "hotjar.com"},
          %{name: "Criteo", domain: "criteo.com"},
          %{name: "Mixpanel", domain: "mixpanel.com"}
        ],
        blocked_trackers: []
      },
      cookie_analysis: %{
        total_count: 45,
        third_party_count: 15,
        tracking_cookies: [
          %{name: "_ga", domain: "google-analytics.com"},
          %{name: "_fbp", domain: "facebook.net"},
          %{name: "_hj", domain: "hotjar.com"}
        ],
        session_count: 5,
        persistent_count: 40,
        samesite_strict_count: 0,
        samesite_lax_count: 2,
        samesite_none_count: 12
      }
    }
  end

  defp partial_data_session do
    %{
      browser_data: %{
        user_agent: "Mozilla/5.0 Firefox",
        vpn_detected: true
      }
    }
  end

  # --- calculate_overall_score/1 ---

  describe "calculate_overall_score/1" do
    test "returns float between 0.0 and 100.0 for any session_id" do
      score = Analyzer.calculate_overall_score("test-session-1")
      assert is_float(score)
      assert score >= 0.0
      assert score <= 100.0
    end

    test "returns 0.0 for non-binary session_id" do
      assert Analyzer.calculate_overall_score(123) == 0.0
      assert Analyzer.calculate_overall_score(nil) == 0.0
    end

    test "returns consistent score for same session without state changes" do
      score1 = Analyzer.calculate_overall_score("consistent-session")
      score2 = Analyzer.calculate_overall_score("consistent-session")
      assert score1 == score2
    end
  end

  # --- calculate_overall_score/2 ---

  describe "calculate_overall_score/2 with explicit session data" do
    test "calculates higher score with VPN and privacy browser" do
      score = Analyzer.calculate_overall_score("vpn-session", high_privacy_session_data())
      assert score > 60.0
    end

    test "calculates lower score with no protection" do
      score = Analyzer.calculate_overall_score("no-protection", low_privacy_session_data())
      assert score < 40.0
    end

    test "VPN presence increases IP protection score" do
      no_vpn = %{browser_data: %{vpn_detected: false}}
      with_vpn = %{browser_data: %{vpn_detected: true}}

      score_no_vpn = Analyzer.calculate_overall_score("s1", no_vpn)
      score_with_vpn = Analyzer.calculate_overall_score("s2", with_vpn)

      assert score_with_vpn > score_no_vpn
    end

    test "blocked trackers improve tracking protection score" do
      no_blocking = %{
        tracking_detection: %{
          detected_trackers: [%{name: "GA"}, %{name: "FB"}],
          blocked_trackers: []
        }
      }

      with_blocking = %{
        tracking_detection: %{
          detected_trackers: [],
          blocked_trackers: [%{name: "GA"}, %{name: "FB"}]
        }
      }

      score_no_block = Analyzer.calculate_overall_score("s1", no_blocking)
      score_with_block = Analyzer.calculate_overall_score("s2", with_blocking)

      assert score_with_block > score_no_block
    end

    test "privacy browser boosts score" do
      chrome = %{browser_data: %{user_agent: "Mozilla/5.0 Chrome"}}
      brave = %{browser_data: %{user_agent: "Mozilla/5.0 Brave"}}

      score_chrome = Analyzer.calculate_overall_score("s1", chrome)
      score_brave = Analyzer.calculate_overall_score("s2", brave)

      assert score_brave > score_chrome
    end

    test "known privacy extensions boost score" do
      no_ext = %{browser_data: %{privacy_extensions: [], security_extensions: []}}

      with_ext = %{
        browser_data: %{
          privacy_extensions: ["uBlock Origin", "Privacy Badger", "NoScript"],
          security_extensions: ["HTTPS Everywhere"]
        }
      }

      score_no = Analyzer.calculate_overall_score("s1", no_ext)
      score_with = Analyzer.calculate_overall_score("s2", with_ext)

      assert score_with > score_no
    end

    test "fingerprint resistance improves browser hardening score" do
      no_fp = %{browser_data: %{}, fingerprint_analysis: %{}}

      with_fp = %{
        browser_data: %{},
        fingerprint_analysis: %{canvas_blocked: true, webgl_blocked: true}
      }

      score_no = Analyzer.calculate_overall_score("s1", no_fp)
      score_with = Analyzer.calculate_overall_score("s2", with_fp)

      assert score_with > score_no
    end

    test "tracking cookies reduce score" do
      no_cookies = %{tracking_detection: %{detected_trackers: [], blocked_trackers: []}}

      with_cookies = %{
        tracking_detection: %{detected_trackers: [], blocked_trackers: []},
        cookie_analysis: %{
          tracking_cookies: [
            %{name: "_ga"},
            %{name: "_fbp"},
            %{name: "_hj"}
          ]
        }
      }

      score_no = Analyzer.calculate_overall_score("s1", no_cookies)
      score_with = Analyzer.calculate_overall_score("s2", with_cookies)

      assert score_with < score_no
    end

    test "empty session data produces baseline score" do
      score = Analyzer.calculate_overall_score("empty", %{})
      assert is_float(score)
      assert score >= 0.0
      assert score <= 100.0
    end
  end

  # --- analyze_with_confidence/1 and analyze_with_confidence/2 ---

  describe "analyze_with_confidence/1" do
    test "returns {:ok, result} with score and confidence" do
      {:ok, result} = Analyzer.analyze_with_confidence("test-session")

      assert is_float(result.score)
      assert is_float(result.confidence)
      assert result.score >= 0.0 and result.score <= 100.0
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "returns error for non-binary session_id" do
      assert {:error, :invalid_session_id} = Analyzer.analyze_with_confidence(nil)
      assert {:error, :invalid_session_id} = Analyzer.analyze_with_confidence(42)
    end
  end

  describe "analyze_with_confidence/2" do
    test "high privacy data produces high score and high confidence" do
      {:ok, result} = Analyzer.analyze_with_confidence("high", high_privacy_session_data())

      assert result.score > 60.0
      assert result.confidence > 0.7
      assert result.data_quality in [:excellent, :good]
    end

    test "low privacy data produces low score with high confidence" do
      {:ok, result} = Analyzer.analyze_with_confidence("low", low_privacy_session_data())

      assert result.score < 40.0
      assert result.confidence > 0.5
    end

    test "empty session data produces low confidence" do
      {:ok, result} = Analyzer.analyze_with_confidence("empty", %{})

      assert result.confidence < 0.3
      assert result.data_quality in [:poor, :insufficient]
    end

    test "partial data produces medium confidence" do
      {:ok, result} = Analyzer.analyze_with_confidence("partial", partial_data_session())

      assert result.confidence > 0.1
      assert result.confidence < 0.9
    end

    test "includes all component scores and confidences" do
      {:ok, result} = Analyzer.analyze_with_confidence("s1", high_privacy_session_data())

      components = result.components
      assert Map.has_key?(components, :ip_protection)
      assert Map.has_key?(components, :dns_protection)
      assert Map.has_key?(components, :tracking_protection)
      assert Map.has_key?(components, :browser_hardening)
      assert Map.has_key?(components, :extension_security)

      for {_name, component} <- components do
        assert Map.has_key?(component, :score)
        assert Map.has_key?(component, :confidence)
        assert component.score >= 0.0 and component.score <= 100.0
        assert component.confidence >= 0.0 and component.confidence <= 1.0
      end
    end

    test "includes protection_level and data_quality" do
      {:ok, result} = Analyzer.analyze_with_confidence("s1", high_privacy_session_data())

      assert result.protection_level in [:minimal, :low, :moderate, :good, :strong, :excellent]
      assert result.data_quality in [:excellent, :good, :fair, :poor, :insufficient]
    end
  end

  # --- evaluate_privacy_protection/1 ---

  describe "evaluate_privacy_protection/1" do
    test "returns {:ok, assessment} with complete structure" do
      {:ok, assessment} = Analyzer.evaluate_privacy_protection("eval-session")

      assert Map.has_key?(assessment, :session_id)
      assert Map.has_key?(assessment, :evaluated_at)
      assert Map.has_key?(assessment, :overall_score)
      assert Map.has_key?(assessment, :overall_confidence)
      assert Map.has_key?(assessment, :protection_level)
      assert Map.has_key?(assessment, :data_quality)
      assert Map.has_key?(assessment, :components)
      assert Map.has_key?(assessment, :recommendations)
      assert Map.has_key?(assessment, :metadata)

      assert assessment.session_id == "eval-session"
      assert assessment.overall_score >= 0.0
      assert assessment.overall_score <= 100.0
      assert assessment.overall_confidence >= 0.0
      assert assessment.overall_confidence <= 1.0
      assert assessment.protection_level in [:minimal, :low, :moderate, :good, :strong, :excellent]
      assert assessment.data_quality in [:excellent, :good, :fair, :poor, :insufficient]
    end

    test "components contain all five analysis areas with confidence" do
      {:ok, assessment} = Analyzer.evaluate_privacy_protection("component-session")

      components = assessment.components
      assert Map.has_key?(components, :ip_protection)
      assert Map.has_key?(components, :dns_protection)
      assert Map.has_key?(components, :tracking_protection)
      assert Map.has_key?(components, :browser_hardening)
      assert Map.has_key?(components, :extension_security)

      for {_name, component} <- components do
        assert Map.has_key?(component, :score)
        assert Map.has_key?(component, :confidence)
        assert component.score >= 0.0
        assert component.score <= 100.0
        assert component.confidence >= 0.0
        assert component.confidence <= 1.0
      end
    end

    test "generates actionable recommendations" do
      {:ok, assessment} = Analyzer.evaluate_privacy_protection("rec-session")

      assert is_list(assessment.recommendations)
      assert assessment.recommendations != []

      for rec <- assessment.recommendations do
        assert is_binary(rec)
        assert String.length(rec) > 10
      end
    end

    test "metadata includes analysis duration" do
      {:ok, assessment} = Analyzer.evaluate_privacy_protection("meta-session")

      assert Map.has_key?(assessment.metadata, :analysis_duration_ms)
      assert assessment.metadata.analysis_duration_ms >= 0
    end

    test "returns error for non-binary session_id" do
      assert {:error, :invalid_session_id} = Analyzer.evaluate_privacy_protection(123)
      assert {:error, :invalid_session_id} = Analyzer.evaluate_privacy_protection(nil)
    end
  end

  # --- detect_vpn_leaks/1 ---

  describe "detect_vpn_leaks/1" do
    test "returns {:ok, result} with leak analysis" do
      {:ok, result} = Analyzer.detect_vpn_leaks("vpn-leak-session")

      assert Map.has_key?(result, :session_id)
      assert Map.has_key?(result, :vpn_detected)
      assert Map.has_key?(result, :leaks_detected)
      assert Map.has_key?(result, :leak_types)
      assert Map.has_key?(result, :risk_level)

      assert is_boolean(result.vpn_detected)
      assert is_boolean(result.leaks_detected)
      assert is_list(result.leak_types)
      assert result.risk_level in [:low, :medium, :high, :critical]
    end

    test "returns error for non-binary session_id" do
      assert {:error, :invalid_session_id} = Analyzer.detect_vpn_leaks(nil)
    end
  end

  # --- test_dns_leaks/1 ---

  describe "test_dns_leaks/1" do
    test "returns {:ok, result} with DNS analysis" do
      {:ok, result} = Analyzer.test_dns_leaks("dns-leak-session")

      assert Map.has_key?(result, :session_id)
      assert Map.has_key?(result, :dns_leaks)
      assert Map.has_key?(result, :dns_servers)
      assert Map.has_key?(result, :using_secure_dns)
      assert Map.has_key?(result, :risk_level)

      assert is_boolean(result.dns_leaks)
      assert is_list(result.dns_servers)
      assert is_boolean(result.using_secure_dns)
      assert result.risk_level in [:low, :medium, :high]
    end

    test "returns error for non-binary session_id" do
      assert {:error, :invalid_session_id} = Analyzer.test_dns_leaks(42)
    end
  end

  # --- analyze_cookies/1 and analyze_cookies/2 ---

  describe "analyze_cookies/1" do
    test "returns {:ok, result} for valid session_id" do
      {:ok, result} = Analyzer.analyze_cookies("cookie-session")

      assert Map.has_key?(result, :session_id)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :risk_level)
      assert result.score >= 0.0 and result.score <= 100.0
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "returns error for non-binary session_id" do
      assert {:error, :invalid_session_id} = Analyzer.analyze_cookies(nil)
    end
  end

  describe "analyze_cookies/2" do
    test "high privacy cookie data produces high score" do
      {:ok, result} = Analyzer.analyze_cookies("s1", high_privacy_session_data())

      assert result.score > 60.0
      assert result.third_party_cookies == 0
      assert result.tracking_cookie_count == 0
      assert result.risk_level == :low
    end

    test "low privacy cookie data produces low score" do
      {:ok, result} = Analyzer.analyze_cookies("s1", low_privacy_session_data())

      assert result.score < 50.0
      assert result.third_party_cookies > 10
      assert result.tracking_cookie_count > 0
      assert result.risk_level in [:high, :critical]
    end

    test "includes samesite distribution" do
      {:ok, result} = Analyzer.analyze_cookies("s1", high_privacy_session_data())

      assert Map.has_key?(result, :samesite_distribution)
      samesite = result.samesite_distribution
      assert Map.has_key?(samesite, :strict)
      assert Map.has_key?(samesite, :lax)
      assert Map.has_key?(samesite, :none)
    end

    test "empty cookie data produces low confidence" do
      {:ok, result} = Analyzer.analyze_cookies("empty", %{})

      assert result.confidence < 0.5
    end

    test "block_all policy produces highest cookie score" do
      block_all = %{browser_data: %{cookie_policy: :block_all}}
      standard = %{browser_data: %{cookie_policy: :standard}}

      {:ok, result_block} = Analyzer.analyze_cookies("s1", block_all)
      {:ok, result_standard} = Analyzer.analyze_cookies("s2", standard)

      assert result_block.score > result_standard.score
    end

    test "third-party cookies penalize score" do
      no_tp = %{cookie_analysis: %{total_count: 5, third_party_count: 0, tracking_cookies: []}}

      with_tp = %{
        cookie_analysis: %{
          total_count: 15,
          third_party_count: 12,
          tracking_cookies: [%{name: "_ga"}, %{name: "_fbp"}]
        }
      }

      {:ok, result_no} = Analyzer.analyze_cookies("s1", no_tp)
      {:ok, result_with} = Analyzer.analyze_cookies("s2", with_tp)

      assert result_no.score > result_with.score
    end

    test "session and persistent cookie counts are reported" do
      data = %{
        cookie_analysis: %{
          total_count: 10,
          third_party_count: 2,
          tracking_cookies: [],
          session_count: 4,
          persistent_count: 6,
          samesite_strict_count: 3,
          samesite_lax_count: 5,
          samesite_none_count: 2
        }
      }

      {:ok, result} = Analyzer.analyze_cookies("s1", data)

      assert result.session_cookies == 4
      assert result.persistent_cookies == 6
    end
  end

  # --- analyze_fingerprinting/1 and analyze_fingerprinting/2 ---

  describe "analyze_fingerprinting/1" do
    test "returns {:ok, result} for valid session_id" do
      {:ok, result} = Analyzer.analyze_fingerprinting("fp-session")

      assert Map.has_key?(result, :session_id)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :vectors)
      assert Map.has_key?(result, :risk_level)
      assert result.score >= 0.0 and result.score <= 100.0
    end

    test "returns error for non-binary session_id" do
      assert {:error, :invalid_session_id} = Analyzer.analyze_fingerprinting(nil)
    end
  end

  describe "analyze_fingerprinting/2" do
    test "all vectors blocked produces high score" do
      {:ok, result} = Analyzer.analyze_fingerprinting("s1", high_privacy_session_data())

      assert result.score > 60.0
      assert result.vectors_protected == 5
      assert result.total_vectors == 5
      assert result.risk_level == :low
    end

    test "no vectors blocked produces low score" do
      no_fp = %{
        fingerprint_analysis: %{
          canvas_blocked: false,
          webgl_blocked: false,
          audio_context_blocked: false,
          font_enumeration_blocked: false,
          screen_resolution_randomized: false,
          fingerprint_scripts: ["fingerprintjs.com/v3.js"],
          fingerprint_scripts_blocked: []
        },
        browser_data: %{fingerprint_protection: :none}
      }

      {:ok, result} = Analyzer.analyze_fingerprinting("s1", no_fp)

      assert result.score < 30.0
      assert result.vectors_protected == 0
      assert result.risk_level in [:high, :critical]
    end

    test "detected fingerprint scripts are identified" do
      data = %{
        fingerprint_analysis: %{
          canvas_blocked: true,
          webgl_blocked: true,
          fingerprint_scripts: ["https://cdn.fingerprintjs.com/v3.js", "https://example.com/track.js"],
          fingerprint_scripts_blocked: []
        }
      }

      {:ok, result} = Analyzer.analyze_fingerprinting("s1", data)

      assert result.fingerprint_scripts_detected == 2
      assert result.known_fingerprinting_services != []
    end

    test "blocked fingerprint scripts improve score" do
      no_block = %{
        fingerprint_analysis: %{
          canvas_blocked: true,
          webgl_blocked: true,
          fingerprint_scripts: ["https://cdn.fingerprintjs.com/v3.js"],
          fingerprint_scripts_blocked: []
        },
        browser_data: %{fingerprint_protection: :standard}
      }

      with_block = %{
        fingerprint_analysis: %{
          canvas_blocked: true,
          webgl_blocked: true,
          fingerprint_scripts: ["https://cdn.fingerprintjs.com/v3.js"],
          fingerprint_scripts_blocked: ["fingerprintjs.com"]
        },
        browser_data: %{fingerprint_protection: :standard}
      }

      {:ok, result_no} = Analyzer.analyze_fingerprinting("s1", no_block)
      {:ok, result_with} = Analyzer.analyze_fingerprinting("s2", with_block)

      assert result_with.score > result_no.score
    end

    test "empty fingerprint data produces low confidence" do
      {:ok, result} = Analyzer.analyze_fingerprinting("empty", %{})

      assert result.confidence < 0.3
    end

    test "vectors map contains all five vectors" do
      {:ok, result} = Analyzer.analyze_fingerprinting("s1", high_privacy_session_data())

      vectors = result.vectors
      assert Map.has_key?(vectors, :canvas_blocked)
      assert Map.has_key?(vectors, :webgl_blocked)
      assert Map.has_key?(vectors, :audio_context_blocked)
      assert Map.has_key?(vectors, :font_enumeration_blocked)
      assert Map.has_key?(vectors, :screen_resolution_randomized)
    end
  end

  # --- Protection Level Mapping ---

  describe "protection level mapping" do
    test "scores map to correct protection levels" do
      {:ok, assessment} = Analyzer.evaluate_privacy_protection("level-session")

      level = assessment.protection_level
      score = assessment.overall_score

      cond do
        score >= 90.0 -> assert level == :excellent
        score >= 75.0 -> assert level == :strong
        score >= 60.0 -> assert level == :good
        score >= 40.0 -> assert level == :moderate
        score >= 20.0 -> assert level == :low
        true -> assert level == :minimal
      end
    end
  end

  # --- Score Ordering Tests ---

  describe "score ordering" do
    test "high privacy session scores higher than low privacy session" do
      high_score = Analyzer.calculate_overall_score("high", high_privacy_session_data())
      low_score = Analyzer.calculate_overall_score("low", low_privacy_session_data())

      assert high_score > low_score
    end

    test "partial data session scores between empty and full" do
      empty_score = Analyzer.calculate_overall_score("empty", minimal_session_data())
      partial_score = Analyzer.calculate_overall_score("partial", partial_data_session())

      # Partial with VPN should score at least as high as empty baseline
      assert partial_score >= empty_score
    end

    test "secure DNS improves score over insecure DNS" do
      insecure = %{browser_data: %{secure_dns: false}}
      secure = %{browser_data: %{secure_dns: true}}

      score_insecure = Analyzer.calculate_overall_score("s1", insecure)
      score_secure = Analyzer.calculate_overall_score("s2", secure)

      assert score_secure > score_insecure
    end
  end

  # --- Edge Cases and Error Handling ---

  describe "edge cases" do
    test "handles empty lists in tracking data" do
      data = %{
        tracking_detection: %{
          detected_trackers: [],
          blocked_trackers: []
        }
      }

      score = Analyzer.calculate_overall_score("s1", data)
      assert is_float(score)
    end

    test "handles nil values gracefully in browser_data" do
      data = %{browser_data: %{user_agent: nil, vpn_detected: nil}}
      score = Analyzer.calculate_overall_score("s1", data)
      assert is_float(score)
    end

    test "handles tracker domains as both strings and maps" do
      string_trackers = %{
        tracking_detection: %{
          detected_trackers: ["google-analytics.com", "facebook.net"],
          blocked_trackers: []
        }
      }

      map_trackers = %{
        tracking_detection: %{
          detected_trackers: [
            %{domain: "google-analytics.com"},
            %{domain: "facebook.net"}
          ],
          blocked_trackers: []
        }
      }

      score_string = Analyzer.calculate_overall_score("s1", string_trackers)
      score_map = Analyzer.calculate_overall_score("s2", map_trackers)

      # Both formats should produce the same score
      assert_in_delta score_string, score_map, 0.01
    end

    test "score never exceeds 100.0 even with maximum data" do
      score = Analyzer.calculate_overall_score("max", high_privacy_session_data())
      assert score <= 100.0
    end

    test "score never goes below 0.0 even with worst data" do
      score = Analyzer.calculate_overall_score("min", low_privacy_session_data())
      assert score >= 0.0
    end

    test "cookie analysis handles zero cookies" do
      {:ok, result} = Analyzer.analyze_cookies("s1", %{
        cookie_analysis: %{
          total_count: 0,
          third_party_count: 0,
          tracking_cookies: [],
          session_count: 0,
          persistent_count: 0,
          samesite_strict_count: 0,
          samesite_lax_count: 0,
          samesite_none_count: 0
        }
      })

      assert result.score >= 0.0
      assert result.total_cookies == 0
    end

    test "fingerprinting analysis handles no scripts" do
      {:ok, result} = Analyzer.analyze_fingerprinting("s1", %{
        fingerprint_analysis: %{
          canvas_blocked: true,
          webgl_blocked: false,
          fingerprint_scripts: [],
          fingerprint_scripts_blocked: []
        }
      })

      assert result.fingerprint_scripts_detected == 0
      assert result.known_fingerprinting_services == []
    end
  end

  # --- Confidence Model Tests ---

  describe "confidence model" do
    test "more data signals produce higher confidence" do
      # No data at all
      {:ok, empty} = Analyzer.analyze_with_confidence("e", %{})

      # Some data
      {:ok, partial} = Analyzer.analyze_with_confidence("p", partial_data_session())

      # Full data
      {:ok, full} = Analyzer.analyze_with_confidence("f", high_privacy_session_data())

      assert full.confidence > partial.confidence
      assert partial.confidence > empty.confidence
    end

    test "data_quality labels match confidence ranges" do
      {:ok, excellent} = Analyzer.analyze_with_confidence("s1", high_privacy_session_data())

      if excellent.confidence >= 0.85 do
        assert excellent.data_quality == :excellent
      end

      {:ok, poor} = Analyzer.analyze_with_confidence("s2", %{})

      if poor.confidence < 0.25 do
        assert poor.data_quality == :insufficient
      end
    end
  end
end
