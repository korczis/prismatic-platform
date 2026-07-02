defmodule Prismatic.Investigations.IRResultTest do
  # doctest  Prismatic.Investigations.IRResult
  # (broken: %{...} placeholder in @doc)

  use Prismatic.DataCase, async: true

  import Prismatic.InvestigationsFixtures

  alias Prismatic.Investigations.IRResult

  describe "validate_email_artifact/1" do
    test "validates correct email format" do
      assert {:ok, result} = IRResult.validate_email_artifact("john@example.com")
      assert result.email == "john@example.com"
      assert result.local == "john"
      assert result.domain == "example.com"
      assert result.tld == "com"
      assert result.valid == true
      refute Map.has_key?(result, :warnings)
    end

    test "detects suspicious TLD" do
      assert {:ok, result} = IRResult.validate_email_artifact("test@suspicious.xyz")
      assert result.valid == true
      assert result.tld == "xyz"
      assert result.warnings == ["suspicious TLD: .xyz"]
    end

    test "detects disposable domain keywords" do
      assert {:ok, result} = IRResult.validate_email_artifact("user@tempemail.com")
      assert result.valid == true
      assert "potentially disposable domain" in result.warnings
    end

    test "detects multiple warnings" do
      assert {:ok, result} = IRResult.validate_email_artifact("test@throwaway-temp.tk")
      assert result.valid == true
      assert "suspicious TLD: .tk" in result.warnings
      assert "potentially disposable domain" in result.warnings
    end

    test "rejects invalid email format" do
      assert {:error, :invalid_email_format} = IRResult.validate_email_artifact("invalid-email")
      assert {:error, :invalid_email_format} = IRResult.validate_email_artifact("@example.com")
      assert {:error, :invalid_email_format} = IRResult.validate_email_artifact("user@")
      assert {:error, :invalid_email_format} = IRResult.validate_email_artifact("user@domain")
    end

    test "rejects empty email" do
      assert {:error, :empty_email} = IRResult.validate_email_artifact("")
      assert {:error, :empty_email} = IRResult.validate_email_artifact("   ")
    end

    test "trims whitespace" do
      assert {:ok, result} = IRResult.validate_email_artifact("  john@example.com  ")
      assert result.email == "john@example.com"
    end
  end

  describe "validate_domain_artifact/1" do
    test "validates simple domain" do
      assert {:ok, result} = IRResult.validate_domain_artifact("example.com")
      assert result.domain == "example.com"
      assert result.tld == "com"
      assert result.subdomain == nil
      assert result.valid == true
    end

    test "extracts subdomain" do
      assert {:ok, result} = IRResult.validate_domain_artifact("www.example.com")
      assert result.domain == "example.com"
      assert result.tld == "com"
      assert result.subdomain == "www"
    end

    test "handles multi-level TLD (co.uk)" do
      assert {:ok, result} = IRResult.validate_domain_artifact("www.example.co.uk")
      assert result.domain == "example.co.uk"
      assert result.tld == "uk"
      assert result.subdomain == "www"
    end

    test "detects suspicious TLD" do
      assert {:ok, result} = IRResult.validate_domain_artifact("phishing.tk")
      assert "suspicious TLD: .tk" in result.warnings
    end

    test "detects suspicious keywords" do
      assert {:ok, result} = IRResult.validate_domain_artifact("phishing-site.com")
      assert "domain contains keyword: phishing" in result.warnings
    end

    test "detects multiple suspicious patterns" do
      assert {:ok, result} = IRResult.validate_domain_artifact("scam-phishing.tk")
      assert "suspicious TLD: .tk" in result.warnings
      assert "domain contains keyword: phishing" in result.warnings
      assert "domain contains keyword: scam" in result.warnings
    end

    test "rejects invalid domain format" do
      assert {:error, :invalid_domain_format} =
               IRResult.validate_domain_artifact("invalid..domain")

      assert {:error, :invalid_domain_format} = IRResult.validate_domain_artifact(".example.com")
      assert {:error, :invalid_domain_format} = IRResult.validate_domain_artifact("example.")
    end

    test "rejects empty domain" do
      assert {:error, :empty_domain} = IRResult.validate_domain_artifact("")
      assert {:error, :empty_domain} = IRResult.validate_domain_artifact("   ")
    end
  end

  describe "extract_mx_patterns/1" do
    test "detects Gmail provider" do
      assert {:ok, result} = IRResult.extract_mx_patterns("gmail.com")
      assert result.provider_detected == "Google Gmail"
      assert result.reputation == :high
      assert result.mx_pattern == "gmail"
    end

    test "detects Google Workspace" do
      assert {:ok, result} = IRResult.extract_mx_patterns("google.com")
      assert result.provider_detected == "Google Workspace"
      assert result.reputation == :high
    end

    test "detects Microsoft providers" do
      assert {:ok, result} = IRResult.extract_mx_patterns("outlook.com")
      assert result.provider_detected == "Microsoft Outlook"
      assert result.reputation == :high
    end

    test "returns unknown for unrecognized domain" do
      assert {:ok, result} = IRResult.extract_mx_patterns("example.com")
      assert result.provider_detected == :unknown
      assert result.reputation == :unknown
      assert result.mx_pattern == nil
    end

    test "propagates domain validation errors" do
      assert {:error, :invalid_domain_format} = IRResult.extract_mx_patterns("invalid..domain")
    end
  end

  describe "validate_ico_artifact/1" do
    test "validates ICO with correct checksum" do
      # Valid ICO: 27074358 (correct checksum)
      assert {:ok, result} = IRResult.validate_ico_artifact("27074358")
      assert result.ico == "27074358"
      assert result.valid == true
      assert result.checksum_valid == true
    end

    test "detects invalid checksum" do
      assert {:ok, result} = IRResult.validate_ico_artifact("12345670")
      assert result.ico == "12345670"
      assert result.valid == false
      assert result.checksum_valid == false
    end

    test "rejects non-digit ICO" do
      assert {:error, :invalid_ico_format} = IRResult.validate_ico_artifact("abcd1234")
      assert {:error, :invalid_ico_format} = IRResult.validate_ico_artifact("1234567x")
    end

    test "rejects wrong length" do
      assert {:error, :invalid_ico_length} = IRResult.validate_ico_artifact("1234567")
      assert {:error, :invalid_ico_length} = IRResult.validate_ico_artifact("123456789")
    end

    test "rejects empty ICO" do
      assert {:error, :empty_ico} = IRResult.validate_ico_artifact("")
      assert {:error, :empty_ico} = IRResult.validate_ico_artifact("   ")
    end

    test "trims whitespace" do
      assert {:ok, result} = IRResult.validate_ico_artifact("  27074358  ")
      assert result.ico == "27074358"
    end
  end

  describe "validate_business_artifact/1" do
    test "validates complete business data" do
      business = %{
        name: "Example s.r.o.",
        ico: "12345678",
        registered_address: "Prague"
      }

      assert {:ok, result} = IRResult.validate_business_artifact(business)
      assert result.valid == true
      assert result.has_name == true
      assert result.has_ico == true
      assert result.has_address == true
      assert result.legal_form == "s.r.o."
    end

    test "detects different legal forms" do
      test_cases = [
        {"Company a.s.", "a.s."},
        {"Firm v.o.s.", "v.o.s."},
        {"Business k.s.", "k.s."},
        {"John Doe OSVČ", "OSVČ"}
      ]

      for {name, expected_form} <- test_cases do
        business = %{
          name: name,
          ico: "12345678",
          registered_address: "Address"
        }

        assert {:ok, result} = IRResult.validate_business_artifact(business)
        assert result.legal_form == expected_form
      end
    end

    test "detects missing fields" do
      business = %{name: "Test"}

      assert {:ok, result} = IRResult.validate_business_artifact(business)
      assert result.valid == false
      assert result.has_name == true
      assert result.has_ico == false
      assert result.has_address == false
      assert :ico in result.missing_fields
      assert :registered_address in result.missing_fields
    end

    test "rejects non-map input" do
      assert {:error, :not_a_map} = IRResult.validate_business_artifact("invalid")
      assert {:error, :not_a_map} = IRResult.validate_business_artifact(123)
      assert {:error, :not_a_map} = IRResult.validate_business_artifact(nil)
    end
  end

  describe "validate_ip_artifact/1" do
    test "validates public IPv4" do
      assert {:ok, result} = IRResult.validate_ip_artifact("8.8.8.8")
      assert result.ip == "8.8.8.8"
      assert result.version == :ipv4
      assert result.valid == true
      assert result.private == false
      assert result.class == "A"
    end

    test "validates private IPv4" do
      test_cases = [
        {"192.168.1.1", true, "C"},
        {"10.0.0.1", true, "A"},
        {"172.16.0.1", true, "B"},
        {"127.0.0.1", true, "A"}
      ]

      for {ip, is_private, class} <- test_cases do
        assert {:ok, result} = IRResult.validate_ip_artifact(ip)
        assert result.private == is_private
        assert result.class == class
      end
    end

    test "validates IPv6" do
      assert {:ok, result} = IRResult.validate_ip_artifact("2001:db8::1")
      assert result.ip == "2001:db8::1"
      assert result.version == :ipv6
      assert result.valid == true
    end

    test "rejects invalid IP format" do
      assert {:error, :invalid_ip_format} = IRResult.validate_ip_artifact("256.1.1.1")
      assert {:error, :invalid_ip_format} = IRResult.validate_ip_artifact("1.2.3")
      assert {:error, :invalid_ip_format} = IRResult.validate_ip_artifact("invalid")
    end

    test "rejects empty IP" do
      assert {:error, :empty_ip} = IRResult.validate_ip_artifact("")
      assert {:error, :empty_ip} = IRResult.validate_ip_artifact("   ")
    end
  end

  describe "validate_country_code/1" do
    test "validates alpha-2 country codes" do
      assert {:ok, result} = IRResult.validate_country_code("CZ")
      assert result.code == "CZ"
      assert result.format == :alpha2
      assert result.valid == true
    end

    test "validates alpha-3 country codes" do
      assert {:ok, result} = IRResult.validate_country_code("CZE")
      assert result.code == "CZE"
      assert result.format == :alpha3
      assert result.valid == true
    end

    test "validates numeric country codes" do
      assert {:ok, result} = IRResult.validate_country_code("203")
      assert result.code == "203"
      assert result.format == :numeric
      assert result.valid == true
    end

    test "detects unknown country codes" do
      assert {:ok, result} = IRResult.validate_country_code("XX")
      assert result.code == "XX"
      assert result.format == :alpha2
      assert result.valid == false
      assert result.warning == "unknown country code"
    end

    test "uppercases input" do
      assert {:ok, result} = IRResult.validate_country_code("cz")
      assert result.code == "CZ"
    end

    test "rejects invalid format" do
      assert {:error, :invalid_country_code_format} =
               IRResult.validate_country_code("INVALID")

      assert {:error, :invalid_country_code_format} = IRResult.validate_country_code("C")
    end

    test "rejects empty code" do
      assert {:error, :empty_code} = IRResult.validate_country_code("")
      assert {:error, :empty_code} = IRResult.validate_country_code("   ")
    end
  end

  describe "detect_social_platform/1" do
    test "detects Twitter from URL" do
      assert {:ok, result} = IRResult.detect_social_platform("https://twitter.com/username")
      assert result.platform == :twitter
      assert result.confidence == :high
      assert result.handle == "username"
    end

    test "detects X.com (new Twitter)" do
      assert {:ok, result} = IRResult.detect_social_platform("https://x.com/username")
      assert result.platform == :twitter
      assert result.handle == "username"
    end

    test "detects LinkedIn" do
      assert {:ok, result} =
               IRResult.detect_social_platform("https://linkedin.com/in/username")

      assert result.platform == :linkedin
      assert result.confidence == :high
      assert result.handle == "username"
    end

    test "detects Facebook" do
      assert {:ok, result} = IRResult.detect_social_platform("https://facebook.com/profile/123")
      assert result.platform == :facebook
      assert result.confidence == :high
      assert result.profile_id == "123"
    end

    test "detects Instagram" do
      assert {:ok, result} = IRResult.detect_social_platform("https://instagram.com/username")
      assert result.platform == :instagram
      assert result.handle == "username"
    end

    test "detects GitHub" do
      assert {:ok, result} = IRResult.detect_social_platform("https://github.com/username")
      assert result.platform == :github
      assert result.handle == "username"
    end

    test "handles @ prefix with medium confidence" do
      assert {:ok, result} = IRResult.detect_social_platform("@username")
      assert result.platform == :linkedin
      assert result.confidence == :medium
      assert result.handle == "username"
    end

    test "returns unknown for unrecognized platform" do
      assert {:ok, result} = IRResult.detect_social_platform("https://unknown-site.com")
      assert result.platform == :unknown
      assert result.confidence == :low
    end

    test "rejects empty input" do
      assert {:error, :empty_input} = IRResult.detect_social_platform("")
      assert {:error, :empty_input} = IRResult.detect_social_platform("   ")
    end
  end

  describe "validate_social_handle/2" do
    test "validates Twitter handle" do
      assert {:ok, result} = IRResult.validate_social_handle(:twitter, "valid_handle123")
      assert result.platform == :twitter
      assert result.handle == "valid_handle123"
      assert result.valid == true
    end

    test "rejects invalid Twitter handle" do
      assert {:error, :invalid_handle_format} =
               IRResult.validate_social_handle(:twitter, "invalid handle!")

      assert {:error, :invalid_handle_format} =
               IRResult.validate_social_handle(:twitter, "toolonghandlenameover15chars")
    end

    test "validates LinkedIn handle" do
      assert {:ok, result} = IRResult.validate_social_handle(:linkedin, "user-name_123")
      assert result.platform == :linkedin
      assert result.valid == true
    end

    test "validates Instagram handle" do
      assert {:ok, result} = IRResult.validate_social_handle(:instagram, "user.name_123")
      assert result.platform == :instagram
      assert result.valid == true
    end

    test "validates GitHub handle" do
      assert {:ok, result} = IRResult.validate_social_handle(:github, "user-name")
      assert result.platform == :github
      assert result.valid == true
    end

    test "removes @ prefix" do
      assert {:ok, result} = IRResult.validate_social_handle(:twitter, "@username")
      assert result.handle == "username"
    end

    test "rejects unsupported platform" do
      assert {:error, :unsupported_platform} =
               IRResult.validate_social_handle(:unknown, "handle")
    end

    test "rejects empty handle" do
      assert {:error, :empty_handle} = IRResult.validate_social_handle(:twitter, "")
      assert {:error, :empty_handle} = IRResult.validate_social_handle(:twitter, "   ")
    end
  end

  # Original IRResult schema tests (changeset, creation helpers)

  describe "changeset/2" do
    setup do
      # Create a test case and run for foreign key constraints
      case_record = case_fixture()
      run = run_fixture(case_record)
      %{run_id: run.id}
    end

    test "validates required fields", %{run_id: run_id} do
      changeset =
        IRResult.changeset(%IRResult{}, %{
          run_id: run_id,
          agent_id: "test-agent",
          artifact_type: :osint_data,
          confidence: 0.9,
          data: %{result: "value"}
        })

      assert changeset.valid?
    end

    test "rejects missing required fields" do
      changeset = IRResult.changeset(%IRResult{}, %{})
      refute changeset.valid?
      assert %{run_id: ["can't be blank"]} = errors_on(changeset)
      assert %{agent_id: ["can't be blank"]} = errors_on(changeset)
      assert %{artifact_type: ["can't be blank"]} = errors_on(changeset)
      assert %{confidence: ["can't be blank"]} = errors_on(changeset)
      assert %{data: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates confidence range", %{run_id: run_id} do
      # Valid confidence
      changeset =
        IRResult.changeset(%IRResult{}, %{
          run_id: run_id,
          agent_id: "agent",
          artifact_type: :osint_data,
          confidence: 0.5,
          data: %{}
        })

      assert changeset.valid?

      # Too low
      changeset =
        IRResult.changeset(%IRResult{}, %{
          run_id: run_id,
          agent_id: "agent",
          artifact_type: :osint_data,
          confidence: -0.1,
          data: %{}
        })

      refute changeset.valid?

      # Too high
      changeset =
        IRResult.changeset(%IRResult{}, %{
          run_id: run_id,
          agent_id: "agent",
          artifact_type: :osint_data,
          confidence: 1.5,
          data: %{}
        })

      refute changeset.valid?
    end

    test "validates agent_id length", %{run_id: run_id} do
      # Too short
      changeset =
        IRResult.changeset(%IRResult{}, %{
          run_id: run_id,
          agent_id: "",
          artifact_type: :osint_data,
          confidence: 0.9,
          data: %{}
        })

      refute changeset.valid?

      # Too long (256 characters)
      long_id = String.duplicate("a", 256)

      changeset =
        IRResult.changeset(%IRResult{}, %{
          run_id: run_id,
          agent_id: long_id,
          artifact_type: :osint_data,
          confidence: 0.9,
          data: %{}
        })

      refute changeset.valid?
    end

    test "validates data is a map", %{run_id: run_id} do
      changeset =
        IRResult.changeset(%IRResult{}, %{
          run_id: run_id,
          agent_id: "agent",
          artifact_type: :osint_data,
          confidence: 0.9,
          data: "not a map"
        })

      refute changeset.valid?
      assert %{data: ["must be a map"]} = errors_on(changeset)
    end

    test "sets timestamp automatically if not provided", %{run_id: run_id} do
      changeset =
        IRResult.changeset(%IRResult{}, %{
          run_id: run_id,
          agent_id: "agent",
          artifact_type: :osint_data,
          confidence: 0.9,
          data: %{}
        })

      assert changeset.valid?
      assert get_change(changeset, :timestamp) != nil
    end
  end

  describe "create_osint_data/5" do
    setup do
      case_record = case_fixture()
      run = run_fixture(case_record)
      %{run_id: run.id}
    end

    test "creates OSINT data changeset", %{run_id: run_id} do
      changeset =
        IRResult.create_osint_data(run_id, "osint-agent", 0.85, %{
          email: "test@example.com",
          breaches: 2
        })

      assert changeset.valid?
      assert get_field(changeset, :artifact_type) == :osint_data
      assert get_field(changeset, :confidence) == 0.85
    end

    test "accepts optional source and metadata", %{run_id: run_id} do
      changeset =
        IRResult.create_osint_data(
          run_id,
          "osint-agent",
          0.85,
          %{data: "value"},
          source: "haveibeenpwned",
          metadata: %{collected_at: "2025-11-14"}
        )

      assert changeset.valid?
      assert get_field(changeset, :source) == "haveibeenpwned"
      assert get_field(changeset, :metadata) == %{collected_at: "2025-11-14"}
    end
  end

  describe "create_analysis/5" do
    setup do
      case_record = case_fixture()
      run = run_fixture(case_record)
      %{run_id: run.id}
    end

    test "creates analysis changeset", %{run_id: run_id} do
      changeset =
        IRResult.create_analysis(run_id, "risk-agent", 0.75, %{
          risk_level: "medium",
          factors: ["data_breaches"]
        })

      assert changeset.valid?
      assert get_field(changeset, :artifact_type) == :analysis
      assert get_field(changeset, :confidence) == 0.75
    end
  end

  describe "create_evidence/5" do
    setup do
      case_record = case_fixture()
      run = run_fixture(case_record)
      %{run_id: run.id}
    end

    test "creates evidence changeset", %{run_id: run_id} do
      changeset =
        IRResult.create_evidence(run_id, "evidence-agent", 0.95, %{
          fact: "verified",
          confidence: "high"
        })

      assert changeset.valid?
      assert get_field(changeset, :artifact_type) == :evidence
      assert get_field(changeset, :confidence) == 0.95
    end
  end
end
