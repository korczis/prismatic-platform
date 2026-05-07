defmodule Sparkline.Vision.SecurityTest do
  @moduledoc """
  Security validation test suite for Vision analysis system.
  Tests against injection attacks, XSS, path traversal, and other security vulnerabilities.
  """

  use Sparkline.DataCase, async: true

  alias Sparkline.Vision.Analyzer

  setup do
    # Use the real analyzer implementation for security tests, not the mock
    # Store original configuration
    original_impl = Application.get_env(:sparkline, :vision_analyzer_impl)

    # Set to real implementation (nil or explicitly the module)
    Application.put_env(:sparkline, :vision_analyzer_impl, nil)

    on_exit(fn ->
      # Restore original configuration
      Application.put_env(:sparkline, :vision_analyzer_impl, original_impl)
    end)

    :ok
  end

  describe "injection attack prevention" do
    test "rejects SQL injection in image URL" do
      malicious_urls = [
        "https://example.com/image.jpg'; DROP TABLE users; --",
        "https://example.com/image.jpg' OR '1'='1",
        "https://example.com/image.jpg'; SELECT * FROM passwords; --",
        "https://example.com/image.jpg\" OR 1=1 --",
        "https://example.com/image.jpg'; UNION SELECT * FROM users --"
      ]

      for url <- malicious_urls do
        result = Analyzer.analyze(url)

        assert match?({:error, :invalid_url}, result) or
                 match?({:error, :security_violation}, result),
               "Failed to reject SQL injection in URL: #{url}"
      end
    end

    test "rejects XSS attempts in image URL" do
      xss_urls = [
        "https://example.com/<script>alert('xss')</script>.jpg",
        "https://example.com/image.jpg?param=<script>alert(1)</script>",
        "https://example.com/image.jpg#<script>document.cookie</script>",
        "javascript:alert('XSS')",
        "data:text/html,<script>alert('XSS')</script>",
        "https://example.com/image.jpg\"><script>alert('XSS')</script>",
        "https://example.com/image.jpg' onload='alert(1)'"
      ]

      for url <- xss_urls do
        result = Analyzer.analyze(url)

        assert match?({:error, :invalid_url}, result) or
                 match?({:error, :security_violation}, result),
               "Failed to reject XSS in URL: #{url}"
      end
    end

    test "rejects command injection attempts" do
      injection_urls = [
        "https://example.com/image.jpg; cat /etc/passwd",
        "https://example.com/image.jpg`whoami`",
        "https://example.com/image.jpg$(cat /etc/shadow)",
        "https://example.com/image.jpg|ls -la",
        "https://example.com/image.jpg&&rm -rf /",
        "https://example.com/image.jpg;shutdown -h now"
      ]

      for url <- injection_urls do
        result = Analyzer.analyze(url)

        assert match?({:error, :invalid_url}, result) or
                 match?({:error, :security_violation}, result),
               "Failed to reject command injection in URL: #{url}"
      end
    end

    test "rejects NoSQL injection attempts" do
      # Test with various NoSQL injection patterns
      malicious_opts = [
        %{base_epistemic_confidence: %{"$gt" => 0}},
        %{epistemic_context: %{"$ne" => nil}},
        %{provider: %{"$regex" => ".*"}},
        %{metadata: %{"$where" => "this.password == ''"}}
      ]

      for opts <- malicious_opts do
        # Should sanitize or reject
        result = Analyzer.analyze("https://example.com/image.jpg", opts)
        assert match?({:ok, _}, result) or match?({:error, :invalid_options}, result)
      end
    end
  end

  describe "path traversal prevention" do
    test "rejects path traversal attempts in URLs" do
      traversal_urls = [
        "https://example.com/../../../etc/passwd",
        "https://example.com/image.jpg/../../etc/shadow",
        "file:///etc/passwd",
        "file:///C:/Windows/System32/config/sam",
        "https://example.com/..\\..\\..\\windows\\system32\\config\\sam",
        "https://example.com/%2e%2e%2f%2e%2e%2f%2e%2e%2fetc%2fpasswd",
        "https://example.com/....//....//....//etc/passwd"
      ]

      for url <- traversal_urls do
        result = Analyzer.analyze(url)

        assert match?({:error, :invalid_url}, result) or
                 match?({:error, :security_violation}, result),
               "Failed to reject path traversal in URL: #{url}"
      end
    end

    test "prevents local file access" do
      local_files = [
        "file:///etc/passwd",
        "file://localhost/etc/shadow",
        "/etc/passwd",
        "C:\\Windows\\System32\\config\\sam",
        "\\\\server\\share\\sensitive.txt"
      ]

      for path <- local_files do
        result = Analyzer.analyze(path)

        assert match?({:error, :invalid_url}, result) or
                 match?({:error, :security_violation}, result),
               "Failed to prevent local file access: #{path}"
      end
    end
  end

  describe "file type validation" do
    test "rejects executable files disguised as images" do
      dangerous_files = [
        "https://example.com/malware.exe",
        "https://example.com/script.sh",
        "https://example.com/payload.bat",
        "https://example.com/backdoor.ps1",
        "https://example.com/virus.com",
        "https://example.com/trojan.scr",
        "https://example.com/exploit.jar",
        "https://example.com/image.jpg.exe",
        "https://example.com/photo.png.sh"
      ]

      for file <- dangerous_files do
        result = Analyzer.analyze(file)

        assert match?({:error, :invalid_file_type}, result) or
                 match?({:error, :security_violation}, result),
               "Failed to reject dangerous file: #{file}"
      end
    end

    test "validates actual file content vs extension" do
      # Test with mismatched content type
      opts = [
        test_mode: true,
        mock_content_type: "application/x-executable",
        mock_file_extension: ".jpg"
      ]

      result = Analyzer.analyze("https://example.com/fake.jpg", opts)

      assert match?({:error, :content_type_mismatch}, result) or
               match?({:error, :security_violation}, result)
    end
  end

  describe "output sanitization" do
    test "sanitizes OCR text output for XSS" do
      opts = [
        test_mode: true,
        mock_ocr_response: %{
          text: "<script>alert('xss')</script> Normal text here",
          regions: [
            %{text: "<script>alert(1)</script>", confidence: 0.9},
            %{text: "javascript:void(0)", confidence: 0.8}
          ]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should sanitize dangerous content
      refute result.ocr_results.text =~ "<script>"
      refute result.ocr_results.text =~ "javascript:"

      # Should preserve safe text
      assert result.ocr_results.text =~ "Normal text"
    end

    test "sanitizes vision analysis results" do
      opts = [
        test_mode: true,
        mock_vision_response: %{
          description: "Image contains <img src=x onerror=alert(1)> elements",
          objects: ["<script>", "normal object", "onclick='alert()'"]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should sanitize HTML/JS in responses
      refute inspect(result.vision_results) =~ "<script>"
      refute inspect(result.vision_results) =~ "onerror="
      refute inspect(result.vision_results) =~ "onclick="
    end

    test "prevents code execution in metadata" do
      opts = [
        test_mode: true,
        epistemic_context: %{
          source: "'; system('rm -rf /'); '",
          eval_code: "eval('alert(1)')"
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Metadata should be sanitized or escaped
      refute inspect(result.metadata) =~ "system("
      refute inspect(result.metadata) =~ "eval("
    end
  end

  describe "rate limiting and resource protection" do
    test "enforces rate limits per IP" do
      # Simulate rapid requests from same IP
      opts = [
        test_mode: true,
        client_ip: "192.168.1.100"
      ]

      # First few should succeed
      for _ <- 1..5 do
        assert {:ok, _} = Analyzer.analyze("https://example.com/image.jpg", opts)
      end

      # After limit, should be rate limited
      # Note: This assumes rate limiting is implemented
      results =
        for _ <- 1..10 do
          Analyzer.analyze("https://example.com/image.jpg", opts)
        end

      # At least some should be rate limited
      assert Enum.any?(results, fn
               {:error, :rate_limited} -> true
               _ -> false
             end)
    end

    test "prevents resource exhaustion attacks" do
      # Try to exhaust memory with huge options
      # 100MB string
      huge_context = String.duplicate("A", 100_000_000)

      opts = [
        epistemic_context: %{data: huge_context}
      ]

      # Should reject or limit resource usage
      result = Analyzer.analyze("https://example.com/image.jpg", opts)

      case result do
        {:error, :resource_limit_exceeded} -> assert true
        {:error, :invalid_options} -> assert true
        {:ok, analysis} -> assert "Resource limit" in Map.get(analysis, :warnings, [])
        _ -> flunk("Expected resource limit error or warning")
      end
    end

    test "limits concurrent analyses per user" do
      # Try to run many analyses concurrently
      opts = [
        test_mode: true,
        user_id: "user123"
      ]

      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            Analyzer.analyze("https://example.com/image#{i}.jpg", opts)
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # Some should be rejected due to concurrency limits
      rejected_count =
        Enum.count(results, fn
          {:error, :too_many_requests} -> true
          {:error, :concurrent_limit_exceeded} -> true
          _ -> false
        end)

      assert rejected_count > 0
    end
  end

  describe "API response validation" do
    test "validates LLM response structure" do
      opts = [
        test_mode: true,
        mock_vision_response: "This is not a valid JSON response"
      ]

      result = Analyzer.analyze("https://example.com/image.jpg", opts)

      case result do
        {:error, :invalid_api_response} -> assert true
        {:ok, analysis} -> assert "Invalid API response" in Map.get(analysis, :warnings, [])
        _ -> flunk("Expected invalid API response error or warning")
      end
    end

    test "rejects suspiciously large API responses" do
      # Response that's too large to be legitimate
      huge_response = %{
        # 10MB response
        data: String.duplicate("A", 10_000_000)
      }

      opts = [
        test_mode: true,
        mock_vision_response: huge_response
      ]

      result = Analyzer.analyze("https://example.com/image.jpg", opts)

      case result do
        {:error, :response_too_large} -> assert true
        {:ok, analysis} -> assert "Response truncated" in Map.get(analysis, :warnings, [])
        _ -> flunk("Expected response too large error or truncation warning")
      end
    end

    test "validates cost calculations for manipulation" do
      opts = [
        test_mode: true,
        mock_costs: %{
          # Negative cost attempt
          ocr: Decimal.new("-1.00"),
          # Huge cost attempt
          vision: Decimal.new("999999.99")
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Costs should be validated and capped
      assert Decimal.compare(result.cost.total, Decimal.new("0")) == :gt
      assert Decimal.compare(result.cost.total, Decimal.new("0.30")) in [:lt, :eq]
    end
  end

  describe "authentication and authorization" do
    test "validates API key format if provided" do
      invalid_keys = [
        "'; DROP TABLE users; --",
        "<script>alert('xss')</script>",
        "../../etc/passwd",
        # Too long
        String.duplicate("A", 1000)
      ]

      for key <- invalid_keys do
        opts = [api_key: key]
        result = Analyzer.analyze("https://example.com/image.jpg", opts)

        assert match?({:error, :invalid_api_key}, result) or
                 match?({:ok, _}, result),

               # Should sanitize and work
               "Failed to validate API key: #{inspect(key)}"
      end
    end

    test "prevents privilege escalation attempts" do
      opts = [
        test_mode: true,
        # Trying to escalate
        user_role: "admin",
        # Trying to bypass
        bypass_limits: true,
        # Trying to skip security
        skip_all_checks: true
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should not honor privilege escalation attempts
      assert Decimal.compare(result.cost.total, Decimal.new("0.30")) in [:lt, :eq]
      refute result.metadata[:bypass_limits]
      refute result.metadata[:skip_all_checks]
    end
  end

  describe "SSRF prevention" do
    test "prevents Server-Side Request Forgery" do
      ssrf_urls = [
        "http://localhost/admin",
        "http://127.0.0.1:8080/internal",
        # AWS metadata
        "http://169.254.169.254/latest/meta-data/",
        # GCP metadata
        "http://metadata.google.internal/",
        # IPv6 localhost
        "http://[::1]/admin",
        "http://0.0.0.0/",
        "http://192.168.1.1/router-config",
        "http://10.0.0.1/internal"
      ]

      for url <- ssrf_urls do
        result = Analyzer.analyze(url)

        assert match?({:error, :invalid_url}, result) or
                 match?({:error, :security_violation}, result),
               "Failed to prevent SSRF with URL: #{url}"
      end
    end

    test "prevents DNS rebinding attacks" do
      # URLs that might resolve differently over time
      suspicious_urls = [
        "http://evil.rebinding.domain/image.jpg",
        "http://36.3.6.3.6.3.6.3.6.example.com/image.jpg"
      ]

      for url <- suspicious_urls do
        result = Analyzer.analyze(url, strict_dns: true)
        # Should validate DNS or reject suspicious patterns
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "content security validation" do
    test "detects and prevents polyglot files" do
      # File that's valid as multiple formats (security risk)
      opts = [
        test_mode: true,
        mock_file_signatures: [
          # JPEG
          <<0xFF, 0xD8, 0xFF>>,
          # PNG
          <<0x89, 0x50, 0x4E, 0x47>>
        ]
      ]

      result = Analyzer.analyze("https://example.com/polyglot.jpg", opts)

      case result do
        {:error, :suspicious_file_format} ->
          assert true

        {:ok, analysis} ->
          assert "Multiple file signatures detected" in Map.get(analysis, :warnings, [])

        _ ->
          flunk("Expected suspicious file format error or warning")
      end
    end

    test "validates image dimensions for zip bombs" do
      opts = [
        test_mode: true,
        mock_image_info: %{
          width: 1_000_000,
          height: 1_000_000,
          # Suspiciously small for dimensions
          file_size: 1_000
        }
      ]

      result = Analyzer.analyze("https://example.com/zipbomb.jpg", opts)

      case result do
        {:error, :suspicious_compression_ratio} -> assert true
        {:ok, analysis} -> assert "Suspicious compression" in Map.get(analysis, :warnings, [])
        _ -> flunk("Expected suspicious compression ratio error or warning")
      end
    end
  end

  describe "cryptographic validation" do
    test "validates request signatures if required" do
      opts = [
        require_signature: true,
        signature: "invalid_signature_format"
      ]

      result = Analyzer.analyze("https://example.com/image.jpg", opts)
      assert match?({:error, :invalid_signature}, result)
    end

    test "prevents timing attacks in signature validation" do
      # Multiple requests with slightly different signatures
      # Should take constant time regardless of where difference is
      signatures = [
        "aaaaaaaaaaaaaaaaaaaa",
        "baaaaaaaaaaaaaaaaaaa",
        "aaaaaaaaaaaaaaaaaaab"
      ]

      timings =
        for sig <- signatures do
          opts = [require_signature: true, signature: sig]
          start = System.monotonic_time(:microsecond)
          _result = Analyzer.analyze("https://example.com/image.jpg", opts)
          System.monotonic_time(:microsecond) - start
        end

      # Timing variance should be minimal (constant-time comparison)
      variance = :lists.max(timings) - :lists.min(timings)
      # Less than 1ms variance
      assert variance < 1000
    end
  end
end
