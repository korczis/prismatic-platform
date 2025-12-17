defmodule PrismaticVisitorIntelligence.Enrichment.CompanyEnricherTest do
  @moduledoc """
  Comprehensive unit tests for CompanyEnricher.
  Tests domain resolution, data formatting, and enrichment providers.
  """

  use PrismaticVisitorIntelligence.DataCase, async: true
  import Mox
  import ExUnit.CaptureLog

  alias PrismaticVisitorIntelligence.Enrichment.CompanyEnricher

  # Setup mocks
  setup :verify_on_exit!

  describe "enrich_from_domain/1" do
    test "successfully enriches valid company domain" do
      expect(ClearbitMock, :company_lookup, fn "techcorp.com" ->
        {:ok, %{
          name: "TechCorp Inc.",
          domain: "techcorp.com",
          industry: "Technology",
          size: "1000-5000",
          location: %{
            country: "US",
            state: "CA",
            city: "San Francisco"
          },
          tags: ["SaaS", "B2B", "Enterprise"],
          linkedin_url: "https://linkedin.com/company/techcorp",
          twitter_handle: "@techcorp",
          founded_year: 2010,
          employee_count: 2500,
          revenue_range: "$100M-$500M"
        }}
      end)

      assert {:ok, enrichment} = CompanyEnricher.enrich_from_domain("techcorp.com")

      assert enrichment.name == "TechCorp Inc."
      assert enrichment.industry == "Technology"
      assert enrichment.size == "1000-5000"
      assert enrichment.location.city == "San Francisco"
      assert "SaaS" in enrichment.tags
    end

    test "handles subdomain extraction" do
      expect(ClearbitMock, :company_lookup, fn "example.com" ->
        {:ok, %{
          name: "Example Corp",
          domain: "example.com",
          industry: "Software"
        }}
      end)

      # Should extract main domain from subdomain
      assert {:ok, enrichment} = CompanyEnricher.enrich_from_domain("app.example.com")
      assert enrichment.name == "Example Corp"
      assert enrichment.domain == "example.com"
    end

    test "handles www prefix" do
      expect(ClearbitMock, :company_lookup, fn "company.com" ->
        {:ok, %{name: "Company Inc.", domain: "company.com"}}
      end)

      assert {:ok, enrichment} = CompanyEnricher.enrich_from_domain("www.company.com")
      assert enrichment.domain == "company.com"
    end

    test "returns error for invalid domain" do
      assert {:error, reason} = CompanyEnricher.enrich_from_domain("not-a-domain")
      assert reason =~ "invalid" || reason =~ "domain"
    end

    test "handles provider API errors" do
      expect(ClearbitMock, :company_lookup, fn _domain ->
        {:error, "API rate limit exceeded"}
      end)

      log = capture_log(fn ->
        assert {:error, reason} = CompanyEnricher.enrich_from_domain("test.com")
        assert reason =~ "rate limit" || reason =~ "API"
      end)

      assert log =~ "Error" || log =~ "Failed"
    end

    test "caches successful enrichments" do
      domain = "cached.com"

      expect(ClearbitMock, :company_lookup, 1, fn ^domain ->
        {:ok, %{name: "Cached Company", domain: domain}}
      end)

      # First call - should hit API
      {:ok, result1} = CompanyEnricher.enrich_from_domain(domain)

      # Second call - should use cache (note: expect called only once)
      {:ok, result2} = CompanyEnricher.enrich_from_domain(domain)

      assert result1 == result2
    end
  end

  describe "enrich_from_ip/1" do
    test "enriches company from IP address" do
      expect(IPIntelligenceMock, :lookup, fn "204.13.12.100" ->
        {:ok, %{
          org: "TechCorp Inc.",
          domain: "techcorp.com",
          asn: "AS12345",
          isp: false,
          business: true
        }}
      end)

      expect(ClearbitMock, :company_lookup, fn "techcorp.com" ->
        {:ok, %{
          name: "TechCorp Inc.",
          domain: "techcorp.com",
          industry: "Technology"
        }}
      end)

      assert {:ok, enrichment} = CompanyEnricher.enrich_from_ip("204.13.12.100")
      assert enrichment.name == "TechCorp Inc."
      assert enrichment.domain == "techcorp.com"
    end

    test "filters out ISP and residential IPs" do
      expect(IPIntelligenceMock, :lookup, fn "192.168.1.1" ->
        {:ok, %{
          org: "Comcast",
          isp: true,
          business: false
        }}
      end)

      assert {:ok, nil} = CompanyEnricher.enrich_from_ip("192.168.1.1")
    end

    test "handles IP lookup failures" do
      expect(IPIntelligenceMock, :lookup, fn _ip ->
        {:error, "IP lookup failed"}
      end)

      assert {:error, _reason} = CompanyEnricher.enrich_from_ip("1.2.3.4")
    end
  end

  describe "multi-provider fallback" do
    test "falls back to secondary provider on primary failure" do
      # Primary provider fails
      expect(ClearbitMock, :company_lookup, fn "company.com" ->
        {:error, "Service unavailable"}
      end)

      # Falls back to secondary
      expect(FullContactMock, :company_lookup, fn "company.com" ->
        {:ok, %{
          name: "Company from FullContact",
          domain: "company.com"
        }}
      end)

      assert {:ok, enrichment} = CompanyEnricher.enrich_with_fallback("company.com")
      assert enrichment.name == "Company from FullContact"
    end

    test "tries all providers in sequence" do
      providers = [:clearbit, :fullcontact, :hunter]

      # All but last provider fail
      expect(ClearbitMock, :company_lookup, fn _ -> {:error, "Failed"} end)
      expect(FullContactMock, :company_lookup, fn _ -> {:error, "Failed"} end)
      expect(HunterMock, :domain_search, fn "test.com" ->
        {:ok, %{
          organization: "Test Company",
          domain: "test.com"
        }}
      end)

      assert {:ok, enrichment} = CompanyEnricher.enrich_with_providers("test.com", providers)
      assert enrichment.name == "Test Company"
    end

    test "returns error when all providers fail" do
      expect(ClearbitMock, :company_lookup, fn _ -> {:error, "Failed"} end)
      expect(FullContactMock, :company_lookup, fn _ -> {:error, "Failed"} end)
      expect(HunterMock, :domain_search, fn _ -> {:error, "Failed"} end)

      assert {:error, reason} = CompanyEnricher.enrich_with_fallback("failing.com")
      assert reason =~ "All providers failed"
    end
  end

  describe "data normalization" do
    test "normalizes company size formats" do
      test_cases = [
        {"1-10", "1-10"},
        {"11-50", "11-50"},
        {"51-200", "51-200"},
        {"201-500", "201-500"},
        {"501-1000", "501-1000"},
        {"1001-5000", "1000-5000"},
        {"5000+", "5000+"},
        {"10000+", "10000+"},
        {"Small", "1-50"},
        {"Medium", "51-500"},
        {"Large", "500+"},
        {"Enterprise", "1000+"}
      ]

      for {input, expected} <- test_cases do
        normalized = CompanyEnricher.normalize_company_size(input)
        assert normalized == expected
      end
    end

    test "normalizes industry classifications" do
      test_cases = [
        {"Software", "Technology"},
        {"Internet Software", "Technology"},
        {"SaaS", "Technology"},
        {"Fintech", "Financial Services"},
        {"Banking", "Financial Services"},
        {"Insurance", "Financial Services"},
        {"Retail", "Retail"},
        {"E-commerce", "Retail"},
        {"Healthcare", "Healthcare"},
        {"Medical Devices", "Healthcare"}
      ]

      for {input, expected} <- test_cases do
        normalized = CompanyEnricher.normalize_industry(input)
        assert normalized == expected
      end
    end

    test "formats location data consistently" do
      location_data = %{
        "country_code" => "US",
        "state_code" => "CA",
        "city_name" => "san francisco",
        "postal" => "94105"
      }

      formatted = CompanyEnricher.format_location(location_data)

      assert formatted.country == "US"
      assert formatted.state == "CA"
      assert formatted.city == "San Francisco"
      assert formatted.postal_code == "94105"
    end

    test "merges data from multiple providers" do
      clearbit_data = %{
        name: "Tech Corp",
        domain: "techcorp.com",
        industry: "Technology",
        size: "1000-5000"
      }

      fullcontact_data = %{
        name: "Tech Corporation Inc.",
        employees: 2500,
        founded: 2010,
        social_profiles: %{
          twitter: "@techcorp",
          linkedin: "techcorp"
        }
      }

      hunter_data = %{
        organization: "Tech Corp",
        email_pattern: "{first}.{last}@techcorp.com",
        technologies: ["AWS", "React", "PostgreSQL"]
      }

      merged = CompanyEnricher.merge_enrichment_data([
        clearbit_data,
        fullcontact_data,
        hunter_data
      ])

      assert merged.name == "Tech Corporation Inc."  # Most complete name
      assert merged.domain == "techcorp.com"
      assert merged.employee_count == 2500
      assert merged.founded_year == 2010
      assert merged.email_pattern == "{first}.{last}@techcorp.com"
      assert "AWS" in merged.technologies
    end
  end

  describe "enrichment scoring" do
    test "calculates data completeness score" do
      complete_data = %{
        name: "Company",
        domain: "company.com",
        industry: "Technology",
        size: "100-500",
        location: %{country: "US", state: "CA", city: "SF"},
        founded_year: 2015,
        employee_count: 250,
        revenue_range: "$10M-$50M",
        description: "Company description",
        tags: ["SaaS", "B2B"],
        social_profiles: %{linkedin: "company", twitter: "@company"}
      }

      partial_data = %{
        name: "Company",
        domain: "company.com"
      }

      complete_score = CompanyEnricher.calculate_completeness_score(complete_data)
      partial_score = CompanyEnricher.calculate_completeness_score(partial_data)

      assert complete_score > 0.8
      assert partial_score < 0.3
      assert complete_score > partial_score
    end

    test "assigns confidence based on data quality" do
      high_quality = %{
        name: "Verified Company Inc.",
        domain: "verified.com",
        industry: "Technology",
        size: "500-1000",
        employee_count: 750,
        revenue_range: "$50M-$100M",
        source: "clearbit",
        last_updated: DateTime.utc_now()
      }

      low_quality = %{
        name: "Maybe Company",
        domain: "maybe.com",
        source: "web_scraping",
        last_updated: DateTime.add(DateTime.utc_now(), -365, :day)
      }

      high_confidence = CompanyEnricher.calculate_confidence(high_quality)
      low_confidence = CompanyEnricher.calculate_confidence(low_quality)

      assert high_confidence > 0.8
      assert low_confidence < 0.5
    end
  end

  describe "special cases" do
    test "handles Fortune 500 companies" do
      expect(ClearbitMock, :company_lookup, fn "microsoft.com" ->
        {:ok, %{
          name: "Microsoft Corporation",
          domain: "microsoft.com",
          industry: "Technology",
          size: "10000+",
          fortune_500: true,
          rank: 21
        }}
      end)

      assert {:ok, enrichment} = CompanyEnricher.enrich_from_domain("microsoft.com")
      assert enrichment.fortune_500 == true
      assert enrichment.size == "10000+"
    end

    test "handles government domains" do
      assert {:ok, enrichment} = CompanyEnricher.enrich_from_domain("nasa.gov")
      assert enrichment.type == "government"
      assert enrichment.name == "NASA"
    end

    test "handles educational institutions" do
      assert {:ok, enrichment} = CompanyEnricher.enrich_from_domain("stanford.edu")
      assert enrichment.type == "education"
      assert enrichment.name =~ "Stanford"
    end

    test "handles international domains" do
      expect(ClearbitMock, :company_lookup, fn "company.co.uk" ->
        {:ok, %{
          name: "UK Company Ltd",
          domain: "company.co.uk",
          location: %{country: "GB"}
        }}
      end)

      assert {:ok, enrichment} = CompanyEnricher.enrich_from_domain("company.co.uk")
      assert enrichment.location.country == "GB"
    end
  end

  describe "performance optimization" do
    test "batch enrichment for multiple domains" do
      domains = ["company1.com", "company2.com", "company3.com"]

      expect(ClearbitMock, :batch_lookup, fn ^domains ->
        {:ok, [
          %{name: "Company 1", domain: "company1.com"},
          %{name: "Company 2", domain: "company2.com"},
          %{name: "Company 3", domain: "company3.com"}
        ]}
      end)

      {:ok, results} = CompanyEnricher.batch_enrich(domains)
      assert length(results) == 3
      assert Enum.at(results, 0).name == "Company 1"
    end

    test "parallel enrichment with timeout" do
      domains = for i <- 1..5, do: "company#{i}.com"

      # Simulate varying response times
      for {domain, delay} <- Enum.zip(domains, [10, 50, 20, 100, 30]) do
        expect(ClearbitMock, :company_lookup, fn ^domain ->
          Process.sleep(delay)
          {:ok, %{name: "Company", domain: domain}}
        end)
      end

      {time, {:ok, results}} = :timer.tc(fn ->
        CompanyEnricher.parallel_enrich(domains, timeout: 200)
      end)

      # Should complete faster than sequential (100ms is longest)
      assert time < 150_000  # microseconds
      assert length(results) == 5
    end

    test "caches with TTL expiration" do
      domain = "ttl-test.com"

      expect(ClearbitMock, :company_lookup, 2, fn ^domain ->
        {:ok, %{name: "TTL Company", domain: domain}}
      end)

      # First call
      {:ok, _result1} = CompanyEnricher.enrich_with_ttl(domain, ttl: 100)

      # Second call within TTL - should use cache
      {:ok, _result2} = CompanyEnricher.enrich_with_ttl(domain, ttl: 100)

      # Wait for TTL to expire
      Process.sleep(150)

      # Third call after TTL - should hit API again
      {:ok, _result3} = CompanyEnricher.enrich_with_ttl(domain, ttl: 100)
    end
  end

  describe "error handling and recovery" do
    test "retries on transient failures" do
      attempt = :counters.new(1, [])

      expect(ClearbitMock, :company_lookup, 3, fn "retry.com" ->
        count = :counters.add(attempt, 1, 1)

        if count < 3 do
          {:error, "Temporary failure"}
        else
          {:ok, %{name: "Retry Company", domain: "retry.com"}}
        end
      end)

      assert {:ok, enrichment} = CompanyEnricher.enrich_with_retry("retry.com", max_retries: 3)
      assert enrichment.name == "Retry Company"
    end

    test "validates enrichment data schema" do
      invalid_data = %{
        name: "",  # Empty name
        domain: "test..com",  # Invalid domain
        size: "invalid",  # Invalid size format
        employee_count: -100  # Negative count
      }

      {:error, errors} = CompanyEnricher.validate_enrichment(invalid_data)
      assert :name in Keyword.keys(errors)
      assert :domain in Keyword.keys(errors)
      assert :size in Keyword.keys(errors)
      assert :employee_count in Keyword.keys(errors)
    end

    test "sanitizes untrusted data" do
      unsafe_data = %{
        name: "<script>alert('xss')</script>Company",
        description: "Company with\x00null bytes",
        domain: "UPPERCASE.COM"
      }

      sanitized = CompanyEnricher.sanitize_data(unsafe_data)

      assert sanitized.name == "Company"
      assert sanitized.description == "Company withnull bytes"
      assert sanitized.domain == "uppercase.com"
    end
  end
end