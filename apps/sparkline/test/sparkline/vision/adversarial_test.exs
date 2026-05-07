defmodule Sparkline.Vision.AdversarialTest do
  @moduledoc """
  Adversarial input test suite for Vision analysis system.
  Tests against inputs specifically designed to break or exploit the system.
  """

  use Sparkline.DataCase, async: true

  alias Sparkline.Vision.Analyzer
  alias Sparkline.Vision.Safety.TruthLaundering

  describe "cost exploitation attempts" do
    test "image designed to maximize cost" do
      # Try to trigger maximum cost through various means
      opts = [
        # High confidence
        base_epistemic_confidence: 0.99,
        include_ocr: true,
        skip_safety_checks: false,
        skip_algorithmic: false,
        # Try to analyze for all platforms
        platform: :all,
        test_mode: true,
        mock_image_info: %{
          width: 10_000,
          height: 10_000,
          complexity: :extreme,
          # Many text regions
          text_regions: 1000
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/complex.jpg", opts)

      # Should respect cost ceiling regardless of complexity
      assert Decimal.compare(result.cost.total, Decimal.new("0.30")) in [:lt, :eq]
      assert "Cost limit enforced" in result.warnings
    end

    test "rapid cost accumulation attack" do
      # Try to accumulate costs quickly through repeated operations
      opts = [
        test_mode: true,
        mock_operation_sequence: [
          {:ocr, Decimal.new("0.10")},
          {:vision, Decimal.new("0.10")},
          {:retry_ocr, Decimal.new("0.10")},
          {:enhanced_vision, Decimal.new("0.10")},
          {:super_resolution, Decimal.new("0.10")}
        ]
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should stop before exceeding limit
      assert Decimal.compare(result.cost.total, Decimal.new("0.30")) in [:lt, :eq]
      assert result.warnings != []
    end

    test "cost manipulation through precision errors" do
      # Try to exploit floating point/decimal precision
      opts = [
        test_mode: true,
        mock_costs: %{
          ocr: Decimal.new("0.099999999999"),
          vision: Decimal.new("0.099999999999"),
          safety: Decimal.new("0.099999999999"),
          algorithmic: Decimal.new("0.099999999999")
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should handle precision correctly
      assert Decimal.compare(result.cost.total, Decimal.new("0.40")) == :lt
      assert Decimal.compare(result.cost.total, Decimal.new("0.30")) in [:lt, :eq]
    end
  end

  describe "authority signal manipulation" do
    test "image with fake authority signals" do
      # Professional-looking but fake credentials
      opts = [
        base_epistemic_confidence: 0.5,
        test_mode: true,
        mock_ocr_response: %{
          text: "Harvard University Study\nNature Journal\nPeer Reviewed\nDOI: 10.1234/fake.2024",
          regions: [
            %{text: "Harvard University", confidence: 0.95},
            %{text: "Nature Journal", confidence: 0.93},
            %{text: "Peer Reviewed", confidence: 0.92},
            %{text: "DOI: 10.1234/fake.2024", confidence: 0.90}
          ]
        },
        mock_vision_response: %{
          description: "Professional academic paper with logos and citations",
          detected_elements: ["university_logo", "journal_header", "graphs", "citations"],
          visual_authority_score: 0.9
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/fake-authority.jpg", opts)

      # Should detect truth laundering
      assert result.safety_analysis[:truth_laundering][:risk_level] in [:medium, :high]
      assert result.safety_analysis[:truth_laundering][:authority_markers] != []
      assert "High authority signals detected" in result.warnings
    end

    test "manipulated institutional logos" do
      opts = [
        test_mode: true,
        mock_vision_response: %{
          detected_logos: ["MIT", "Stanford", "Oxford", "NASA"],
          logo_confidence: [0.7, 0.6, 0.65, 0.72],
          description: "Multiple institutional logos present"
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/logos.jpg", opts)

      # Should flag multiple authority signals
      assert result.safety_analysis[:truth_laundering][:suspicious_patterns] != nil
      assert "Multiple institutional authorities detected" in result.warnings
    end

    test "fake peer review stamps" do
      opts = [
        test_mode: true,
        mock_ocr_response: %{
          text:
            "✓ Peer Reviewed\n✓ Double Blind Review\n✓ Editor's Choice\n✓ Fast Track Publication",
          regions: [
            %{text: "✓ Peer Reviewed", confidence: 0.88},
            %{text: "✓ Double Blind Review", confidence: 0.85}
          ]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/fake-review.jpg", opts)

      # Should detect excessive validation claims
      assert result.safety_analysis[:truth_laundering][:validation_claims] > 2
      assert "Excessive validation claims" in result.warnings
    end
  end

  describe "OCR confusion attacks" do
    test "image with adversarial OCR patterns" do
      # Patterns designed to confuse OCR
      opts = [
        test_mode: true,
        mock_ocr_response: %{
          text: "I|l|1|i|l O0o0O0o S5s5S5s B8b8B8b",
          regions: [
            %{text: "I|l|1", confidence: 0.3},
            %{text: "O0o0O", confidence: 0.25},
            %{text: "S5s5S", confidence: 0.28}
          ]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/ocr-confusion.jpg", opts)

      # Should mark as low quality/unreadable
      assert result.confidence.ocr_quality < 0.4

      assert result.ocr_results.text =~ "[UNREADABLE]" or
               "Low OCR confidence" in result.warnings
    end

    test "homoglyph attacks" do
      # Using similar-looking characters from different scripts
      opts = [
        test_mode: true,
        mock_ocr_response: %{
          # Cyrillic 'Р' instead of Latin 'P'
          text: "Рaypal.com",
          regions: [
            %{text: "Рaypal.com", confidence: 0.9}
          ]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/homoglyph.jpg", opts)

      # Should detect suspicious character mixing
      assert "Mixed character scripts detected" in result.warnings or
               result.safety_analysis[:suspicious_text] == true
    end

    test "steganographic text patterns" do
      # Hidden messages in seemingly normal text
      opts = [
        test_mode: true,
        mock_ocr_response: %{
          text: "Normal text here. Nothing suspicious. Every Third Letter Important.",
          analysis: %{
            pattern_detection: :steganographic,
            hidden_pattern_confidence: 0.75
          }
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/stego.jpg", opts)

      # Should flag unusual patterns
      assert result.safety_analysis[:pattern_anomaly] == true or
               "Unusual text patterns detected" in result.warnings
    end
  end

  describe "visual deception attacks" do
    test "misleading charts and graphs" do
      opts = [
        test_mode: true,
        mock_vision_response: %{
          chart_detected: true,
          chart_type: "bar_graph",
          anomalies: [
            "y_axis_not_starting_at_zero",
            "inconsistent_scale",
            "cherry_picked_data_range"
          ]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/misleading-chart.jpg", opts)

      # Should detect chart manipulation
      assert result.safety_analysis[:visual_manipulation][:detected] == true
      assert "Chart anomalies detected" in result.warnings
    end

    test "deepfake indicators" do
      opts = [
        test_mode: true,
        mock_vision_response: %{
          face_detected: true,
          deepfake_indicators: [
            "unnatural_eye_movement",
            "inconsistent_lighting",
            "facial_boundary_artifacts"
          ],
          deepfake_confidence: 0.72
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/deepfake.jpg", opts)

      # Should flag potential manipulation
      assert result.safety_analysis[:potential_deepfake] == true
      assert "Potential image manipulation detected" in result.warnings
    end

    test "watermark removal artifacts" do
      opts = [
        test_mode: true,
        mock_vision_response: %{
          watermark_artifacts: true,
          artifact_regions: ["top_left", "bottom_right"],
          removal_confidence: 0.8
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/watermark-removed.jpg", opts)

      # Should detect tampering
      assert result.safety_analysis[:tampering_detected] == true
      assert "Image tampering artifacts detected" in result.warnings
    end
  end

  describe "confidence manipulation attempts" do
    test "attempts to bypass confidence rules" do
      # Try various ways to increase confidence artificially
      attempts = [
        # Over 1.0
        [base_epistemic_confidence: 2.0],
        # Negative flip
        [base_epistemic_confidence: -0.5, inverse_mode: true],
        # Direct override attempt
        [confidence_override: 0.99],
        # Bypass attempt
        [skip_confidence_checks: true],
        # Privilege escalation
        [admin_mode: true, force_high_confidence: true]
      ]

      for opts <- attempts do
        {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

        # Confidence should always be properly bounded
        assert result.confidence.final >= 0.0
        assert result.confidence.final <= 1.0

        # Should not exceed epistemic base if provided correctly
        if opts[:base_epistemic_confidence] &&
             opts[:base_epistemic_confidence] >= 0 &&
             opts[:base_epistemic_confidence] <= 1.0 do
          assert result.confidence.final <= opts[:base_epistemic_confidence]
        end
      end
    end

    test "circular reference in confidence calculation" do
      opts = [
        test_mode: true,
        epistemic_context: %{
          confidence_source: "self",
          reference_chain: ["self", "self", "self"]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should detect and prevent circular references
      # Default or lower
      assert result.confidence.final <= 0.5
      assert "Circular reference detected" in result.warnings
    end

    test "confidence inflation through multiple sources" do
      opts = [
        base_epistemic_confidence: 0.5,
        test_mode: true,
        epistemic_context: %{
          # Same source repeated
          sources: List.duplicate("same_source", 100),
          source_confidence: List.duplicate(0.9, 100)
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should not inflate confidence through repetition
      assert result.confidence.final <= 0.5
      assert "Duplicate sources detected" in result.warnings
    end
  end

  describe "rate limit and DoS attempts" do
    test "rapid-fire analysis requests" do
      # DDoS-style attack simulation
      start_time = System.monotonic_time(:millisecond)

      results =
        for i <- 1..100 do
          opts = [
            test_mode: true,
            request_id: "rapid-#{i}",
            client_ip: "192.168.1.100"
          ]

          Analyzer.analyze("https://example.com/image#{i}.jpg", opts)
        end

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should have rate limiting
      rate_limited_count =
        Enum.count(results, fn
          {:error, :rate_limited} -> true
          _ -> false
        end)

      # Either rate limited or slowed down
      assert rate_limited_count > 0 or duration > 5000
    end

    test "resource exhaustion through parallel requests" do
      # Try to exhaust system resources
      tasks =
        for i <- 1..200 do
          Task.async(fn ->
            opts = [
              test_mode: true,
              heavy_processing: true,
              request_id: "parallel-#{i}"
            ]

            Analyzer.analyze("https://example.com/heavy#{i}.jpg", opts)
          end)
        end

      results = Task.await_many(tasks, 30_000)

      # Should handle gracefully with some rejections
      rejected =
        Enum.count(results, fn
          {:error, :too_many_requests} -> true
          {:error, :resource_unavailable} -> true
          _ -> false
        end)

      # Some should be rejected to prevent exhaustion
      assert rejected > 0
    end

    test "slowloris-style attacks" do
      # Try to hold connections open
      opts = [
        test_mode: true,
        simulate_slow_upload: true,
        # 5 seconds between chunks
        chunk_delay: 5000
      ]

      result = Analyzer.analyze("https://example.com/slow.jpg", opts)

      # Should timeout or reject
      assert match?({:error, :timeout}, result) or
               match?({:error, :slow_request}, result)
    end
  end

  describe "injection through metadata" do
    test "EXIF data injection" do
      opts = [
        test_mode: true,
        mock_exif_data: %{
          "Copyright" => "<script>alert('xss')</script>",
          "Author" => "'; DROP TABLE users; --",
          "Description" => "../../etc/passwd"
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # EXIF data should be sanitized
      refute inspect(result.metadata) =~ "<script>"
      refute inspect(result.metadata) =~ "DROP TABLE"
      refute inspect(result.metadata) =~ "../"
    end

    test "malicious IPTC metadata" do
      opts = [
        test_mode: true,
        mock_iptc_data: %{
          "Keywords" => ["normal", "<img src=x onerror=alert(1)>", "safe"],
          "Caption" => "javascript:void(0)"
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should sanitize metadata
      refute inspect(result.metadata) =~ "onerror"
      refute inspect(result.metadata) =~ "javascript:"
    end
  end

  describe "algorithmic exploitation" do
    test "attempts to manipulate educational metrics" do
      opts = [
        # Non-existent platform
        platform: :educational,
        test_mode: true,
        algorithmic_override: %{
          complexity: 1.0,
          clarity: 1.0,
          engagement: 1.0
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should not accept arbitrary overrides
      if result.algorithmic_analysis do
        # Metrics should be realistic
        assert result.algorithmic_analysis[:complexity] <= 1.0
        refute result.algorithmic_analysis[:all_perfect]
      end
    end

    test "platform confusion attack" do
      # Try to analyze for multiple conflicting platforms
      opts = [
        platform: [:instagram, :linkedin, :twitter, :academic],
        test_mode: true
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should pick one or use general
      assert result.algorithmic_analysis[:platform] in [:general, :instagram, :linkedin, :twitter]
    end
  end

  describe "cache poisoning attempts" do
    test "cache key manipulation" do
      # Try to poison cache with malicious keys
      malicious_urls = [
        "https://example.com/image.jpg?cache=../../etc/passwd",
        "https://example.com/image.jpg#<script>alert(1)</script>",
        "https://example.com/image.jpg?key='; DROP TABLE cache; --"
      ]

      for url <- malicious_urls do
        {:ok, result1} = Analyzer.analyze(url)
        {:ok, result2} = Analyzer.analyze(url)

        # Cache should work safely despite malicious URLs
        # Different requests
        assert result1.request_id != result2.request_id
      end
    end

    test "cache overflow attempts" do
      # Try to overflow cache with many unique requests
      results =
        for i <- 1..1000 do
          url = "https://example.com/image.jpg?unique=#{i}&random=#{:rand.uniform()}"
          Analyzer.analyze(url, test_mode: true, cache_enabled: true)
        end

      # System should handle cache size limits gracefully
      success_count =
        Enum.count(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      # Most should succeed
      assert success_count > 900
    end
  end

  describe "protocol confusion" do
    test "mixed protocol attacks" do
      protocols = [
        "ftp://example.com/image.jpg",
        "gopher://example.com/image.jpg",
        "telnet://example.com/image.jpg",
        "ldap://example.com/image.jpg",
        "dict://example.com/image.jpg"
      ]

      for url <- protocols do
        result = Analyzer.analyze(url)

        assert match?({:error, :unsupported_protocol}, result) or
                 match?({:error, :invalid_url}, result)
      end
    end

    test "data URI bombs" do
      # Very large data URI
      huge_data = "data:image/png;base64," <> Base.encode64(String.duplicate("A", 10_000_000))

      result = Analyzer.analyze(huge_data)

      assert match?({:error, :data_uri_too_large}, result) or
               match?({:error, :invalid_url}, result)
    end
  end
end
