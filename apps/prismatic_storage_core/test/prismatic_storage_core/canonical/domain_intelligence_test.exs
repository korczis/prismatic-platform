defmodule PrismaticStorageCore.Canonical.DomainIntelligenceTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageCore.Canonical.DomainIntelligence

  describe "new/2" do
    test "creates domain intelligence profile from valid domain" do
      {:ok, profile} = DomainIntelligence.new("example.com")

      assert profile.domain_name == "example.com"
      assert profile.normalized_domain == "example.com"
      assert profile.tld == "com"
      assert profile.canonical_type == "domain_intelligence"
      assert profile.analysis_status == :pending
    end

    test "rejects invalid domain format" do
      assert {:error, "Invalid domain format"} = DomainIntelligence.new("not-a-domain")
      assert {:error, "Invalid domain format"} = DomainIntelligence.new("nodot")
      assert {:error, "Invalid domain format"} = DomainIntelligence.new("http://")
    end

    test "sets all canonical base fields" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      assert is_binary(profile.canonical_id)
      assert profile.primary_key == "test.com"
      assert profile.alternate_keys == ["www.test.com"]
      refute is_nil(profile.created_at)
      refute is_nil(profile.updated_at)
      assert is_map(profile.version_info)
      assert is_list(profile.sources)
      assert length(profile.sources) == 1
    end

    test "normalizes domain by removing http/https" do
      {:ok, profile1} = DomainIntelligence.new("http://example.com")
      {:ok, profile2} = DomainIntelligence.new("https://example.com")

      assert profile1.domain_name == "example.com"
      assert profile2.domain_name == "example.com"
    end

    test "normalizes domain by removing www prefix" do
      {:ok, profile} = DomainIntelligence.new("www.example.com")

      assert profile.domain_name == "example.com"
      assert profile.normalized_domain == "example.com"
    end

    test "normalizes domain by removing trailing paths" do
      {:ok, profile} = DomainIntelligence.new("example.com/path/to/page")

      assert profile.domain_name == "example.com"
      assert profile.normalized_domain == "example.com"
    end

    test "handles mixed case domains" do
      {:ok, profile} = DomainIntelligence.new("Example.COM")

      assert profile.domain_name == "example.com"
      assert profile.normalized_domain == "example.com"
    end

    test "extracts TLD correctly" do
      {:ok, profile1} = DomainIntelligence.new("example.com")
      {:ok, profile2} = DomainIntelligence.new("example.co.uk")
      {:ok, profile3} = DomainIntelligence.new("example.org")

      assert profile1.tld == "com"
      assert profile2.tld == "uk"
      assert profile3.tld == "org"
    end

    test "initializes all required data structures" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      assert is_map(profile.dns_analysis)
      assert is_map(profile.ssl_analysis)
      assert is_map(profile.hosting_analysis)
      assert is_map(profile.website_analysis)
      assert is_map(profile.whois_analysis)
      assert is_map(profile.security_analysis)
      assert is_map(profile.semantic_tags)
      assert is_map(profile.relationships)
      assert is_map(profile.storage_hints)
      assert is_map(profile.quality_metrics)
    end

    test "sets default scores" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      assert profile.overall_risk_score == 0.5
      assert profile.reputation_score == 0.5
      assert profile.infrastructure_score == 0.5
      assert profile.security_score == 0.5
      assert profile.intelligence_completeness == 0.1
    end

    test "initializes subdomain count to zero" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      assert profile.subdomain_count == 0
      assert profile.related_domains == []
    end
  end

  describe "analyze/1" do
    test "performs comprehensive domain analysis" do
      {:ok, profile} = DomainIntelligence.new("example.com")

      {:ok, analyzed} = DomainIntelligence.analyze(profile)

      assert analyzed.analysis_status == :complete
      refute is_nil(analyzed.last_full_analysis)
    end

    test "recalculates all scores after analysis" do
      {:ok, profile} = DomainIntelligence.new("example.com")

      {:ok, analyzed} = DomainIntelligence.analyze(profile)

      assert is_float(analyzed.overall_risk_score)
      assert is_float(analyzed.reputation_score)
      assert is_float(analyzed.infrastructure_score)
      assert is_float(analyzed.security_score)
      assert is_float(analyzed.intelligence_completeness)
    end
  end

  describe "calculate_risk_score/1" do
    test "calculates risk score from profile data" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      score = DomainIntelligence.calculate_risk_score(profile)

      assert is_float(score)
      assert score >= 0.0 and score <= 1.0
    end

    test "risk score is rounded to 3 decimal places" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      score = DomainIntelligence.calculate_risk_score(profile)

      assert Float.round(score, 3) == score
    end

    test "risk score is weighted correctly" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      # Security: 50%, Reputation: 30%, Infrastructure: 20%
      score = DomainIntelligence.calculate_risk_score(profile)

      assert score > 0.0
      assert score < 1.0
    end
  end

  describe "extract_subdomains/1" do
    test "extracts unique subdomains from analysis" do
      {:ok, profile} = DomainIntelligence.new("example.com")

      subdomains = DomainIntelligence.extract_subdomains(profile)

      assert is_list(subdomains)
      # Ensure uniqueness
      assert Enum.uniq(subdomains) == subdomains
    end

    test "filters out non-binary values" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      subdomains = DomainIntelligence.extract_subdomains(profile)

      assert Enum.all?(subdomains, &is_binary/1)
    end
  end

  describe "extract_searchable_content/1" do
    test "extracts all relevant domain parts" do
      {:ok, profile} = DomainIntelligence.new("example.com")

      content = DomainIntelligence.extract_searchable_content(profile)

      assert String.contains?(content, "example.com")
    end

    test "returns non-empty string" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      content = DomainIntelligence.extract_searchable_content(profile)

      assert is_binary(content)
      assert String.length(content) > 0
    end

    test "content is trimmed" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      content = DomainIntelligence.extract_searchable_content(profile)

      assert content == String.trim(content)
    end
  end

  describe "dns_analysis structure" do
    test "initializes with empty DNS data" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      dns = profile.dns_analysis

      assert dns.a_records == []
      assert dns.aaaa_records == []
      assert dns.mx_records == []
      assert dns.ns_records == []
      assert dns.txt_records == []
      assert dns.cname_records == []
      assert is_nil(dns.spf_record)
      assert is_nil(dns.dmarc_record)
      assert dns.dkim_records == []
      assert is_nil(dns.dnssec_enabled)
      assert is_nil(dns.last_dns_check)
    end
  end

  describe "ssl_analysis structure" do
    test "initializes with empty SSL data" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      ssl = profile.ssl_analysis

      assert ssl.certificates == []
      assert is_nil(ssl.ssl_grade)
      assert ssl.tls_versions == []
      assert ssl.cipher_suites == []
      assert is_nil(ssl.hsts_enabled)
      assert is_nil(ssl.hpkp_enabled)
      assert is_nil(ssl.last_ssl_check)
    end
  end

  describe "hosting_analysis structure" do
    test "initializes with empty hosting data" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      hosting = profile.hosting_analysis

      assert is_nil(hosting.hosting_provider)
      assert is_nil(hosting.hosting_country)
      assert is_nil(hosting.hosting_organization)
      assert hosting.ip_addresses == []
      assert is_nil(hosting.cdn_provider)
      assert is_nil(hosting.cloud_provider)
      assert is_nil(hosting.load_balancer)
      assert is_nil(hosting.reverse_proxy)
    end
  end

  describe "website_analysis structure" do
    test "initializes with empty website data" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      website = profile.website_analysis

      assert is_nil(website.title)
      assert is_nil(website.description)
      assert website.keywords == []
      assert is_nil(website.language)
      assert website.technologies == []
      assert is_nil(website.cms_platform)
      assert website.analytics_platforms == []
      assert website.advertising_networks == []
      assert website.social_media_links == []
      assert is_map(website.contact_info)
      assert website.contact_info.emails == []
      assert website.contact_info.phones == []
      assert website.contact_info.addresses == []
      assert is_nil(website.last_crawled)
      assert is_nil(website.http_status)
      assert website.redirect_chain == []
      assert is_nil(website.final_url)
    end
  end

  describe "whois_analysis structure" do
    test "initializes with empty WHOIS data" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      whois = profile.whois_analysis

      assert is_nil(whois.registrar)
      assert is_nil(whois.registrant)
      assert is_nil(whois.admin_contact)
      assert is_nil(whois.tech_contact)
      assert is_nil(whois.created_date)
      assert is_nil(whois.updated_date)
      assert is_nil(whois.expires_date)
      assert whois.nameservers == []
      assert whois.status == []
      assert is_nil(whois.privacy_protection)
      assert is_nil(whois.last_whois_check)
    end
  end

  describe "security_analysis structure" do
    test "initializes with default security data" do
      {:ok, profile} = DomainIntelligence.new("test.com")

      security = profile.security_analysis

      assert security.reputation_score == 0.5
      assert security.threat_categories == []
      assert security.malware_detections == []
      assert security.phishing_reports == []
      assert security.spam_reports == []
      assert security.blacklist_status == []
      assert is_map(security.security_headers)
      assert is_nil(security.security_headers.csp)
      assert is_nil(security.security_headers.x_frame_options)
      assert is_nil(security.security_headers.x_content_type_options)
      assert is_nil(security.security_headers.x_xss_protection)
      assert is_nil(security.security_headers.referrer_policy)
      assert security.vulnerability_reports == []
    end
  end
end
