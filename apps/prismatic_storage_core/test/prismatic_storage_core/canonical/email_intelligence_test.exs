defmodule PrismaticStorageCore.Canonical.EmailIntelligenceTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageCore.Canonical.EmailIntelligence

  describe "new/2" do
    test "creates email intelligence profile from valid email" do
      {:ok, profile} = EmailIntelligence.new("user@example.com")

      assert profile.email_address == "user@example.com"
      assert profile.normalized_email == "user@example.com"
      assert profile.local_part == "user"
      assert profile.domain_part == "example.com"
      assert profile.canonical_type == "email_intelligence"
      assert profile.enrichment_status == :pending
    end

    test "rejects invalid email format" do
      assert {:error, "Invalid email format"} = EmailIntelligence.new("not-an-email")
      assert {:error, "Invalid email format"} = EmailIntelligence.new("missing@")
      assert {:error, "Invalid email format"} = EmailIntelligence.new("@example.com")
      assert {:error, "Invalid email format"} = EmailIntelligence.new("no-at-sign")
    end

    test "sets all canonical base fields" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      assert is_binary(profile.canonical_id)
      assert profile.primary_key == "test@example.com"
      assert profile.alternate_keys == ["test", "example.com"]
      refute is_nil(profile.created_at)
      refute is_nil(profile.updated_at)
      assert is_map(profile.version_info)
      assert is_list(profile.sources)
      assert length(profile.sources) == 1
    end

    test "normalizes email address to lowercase" do
      {:ok, profile} = EmailIntelligence.new("User@Example.COM")

      assert profile.email_address == "user@example.com"
      assert profile.normalized_email == "user@example.com"
      assert profile.local_part == "user"
      assert profile.domain_part == "example.com"
    end

    test "trims whitespace from email" do
      {:ok, profile} = EmailIntelligence.new("  test@example.com  ")

      assert profile.email_address == "test@example.com"
      assert profile.normalized_email == "test@example.com"
    end

    test "initializes all required data structures" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      assert is_map(profile.validation_info)
      assert is_map(profile.provider_analysis)
      assert is_map(profile.breach_associations)
      assert is_map(profile.online_presence)
      assert is_map(profile.demographic_insights)
      assert is_map(profile.semantic_tags)
      assert is_map(profile.relationships)
      assert is_map(profile.storage_hints)
      assert is_map(profile.quality_metrics)
    end

    test "sets default scores" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      assert profile.overall_risk_score == 0.5
      assert profile.trust_score == 0.5
      assert profile.reputation_score == 0.5
      assert profile.intelligence_completeness == 0.1
    end
  end

  describe "validate_email/1" do
    test "validates proper email address" do
      {:ok, validation} = EmailIntelligence.validate_email("valid@example.com")

      assert validation.is_valid
      assert validation.validation_method == "comprehensive"
      assert validation.validation_confidence > 0.0
      refute is_nil(validation.last_validated)
    end

    test "rejects malformed email" do
      assert {:error, "Invalid email format"} = EmailIntelligence.validate_email("bad-email")
      assert {:error, "Invalid email format"} = EmailIntelligence.validate_email("@domain.com")
      assert {:error, "Invalid email format"} = EmailIntelligence.validate_email("user@")
    end

    test "returns validation metadata" do
      {:ok, validation} = EmailIntelligence.validate_email("test@example.com")

      assert is_boolean(validation.is_valid)
      assert is_list(validation.mx_records)
      refute validation.is_disposable
      refute validation.is_role_based
    end
  end

  describe "calculate_risk_score/1" do
    test "calculates risk score from profile data" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      score = EmailIntelligence.calculate_risk_score(profile)

      assert is_float(score)
      assert score >= 0.0 and score <= 1.0
    end

    test "risk score is rounded to 3 decimal places" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      score = EmailIntelligence.calculate_risk_score(profile)

      # Check that score has at most 3 decimal places
      assert Float.round(score, 3) == score
    end

    test "risk score is weighted by multiple factors" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      # Default risk should be balanced (around 0.3-0.4)
      score = EmailIntelligence.calculate_risk_score(profile)

      assert score > 0.0
      assert score < 1.0
    end
  end

  describe "extract_searchable_content/1" do
    test "extracts all relevant email parts" do
      {:ok, profile} = EmailIntelligence.new("john.doe@company.com")

      content = EmailIntelligence.extract_searchable_content(profile)

      assert String.contains?(content, "john.doe@company.com")
      assert String.contains?(content, "john.doe")
      assert String.contains?(content, "company.com")
    end

    test "returns non-empty string" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      content = EmailIntelligence.extract_searchable_content(profile)

      assert is_binary(content)
      assert String.length(content) > 0
    end

    test "content is trimmed" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      content = EmailIntelligence.extract_searchable_content(profile)

      assert content == String.trim(content)
    end
  end

  describe "enrich/2" do
    test "updates profile with enrichment data" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      enrichment_data = %{
        social_profiles: [%{platform: "linkedin", username: "test"}]
      }

      {:ok, enriched} = EmailIntelligence.enrich(profile, enrichment_data)

      assert enriched.canonical_id == profile.canonical_id
      refute is_nil(enriched.last_intelligence_update)
    end

    test "recalculates scores after enrichment" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      {:ok, enriched} = EmailIntelligence.enrich(profile, %{})

      assert is_float(enriched.overall_risk_score)
      assert is_float(enriched.intelligence_completeness)
    end
  end

  describe "validation_info structure" do
    test "contains all required fields" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      validation = profile.validation_info

      assert Map.has_key?(validation, :is_valid)
      assert Map.has_key?(validation, :is_deliverable)
      assert Map.has_key?(validation, :is_disposable)
      assert Map.has_key?(validation, :is_role_based)
      assert Map.has_key?(validation, :validation_method)
      assert Map.has_key?(validation, :mx_records)
      assert Map.has_key?(validation, :smtp_validated)
      assert Map.has_key?(validation, :last_validated)
      assert Map.has_key?(validation, :validation_confidence)
    end
  end

  describe "provider_analysis structure" do
    test "initializes with domain information" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      provider = profile.provider_analysis

      assert provider.domain == "example.com"
      assert provider.provider_type == :unknown
      assert provider.security_rating == :unknown
      assert provider.privacy_rating == :unknown
    end
  end

  describe "breach_associations structure" do
    test "initializes with empty breach data" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      breach = profile.breach_associations

      assert breach.known_breaches == []
      assert breach.total_breaches == 0
      assert is_nil(breach.latest_breach_date)
      assert breach.risk_score == 0.0
    end
  end

  describe "online_presence structure" do
    test "initializes with empty presence data" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      presence = profile.online_presence

      assert presence.social_profiles == []
      assert presence.professional_profiles == []
      assert presence.websites == []
    end
  end

  describe "demographic_insights structure" do
    test "initializes with nil demographic data" do
      {:ok, profile} = EmailIntelligence.new("test@example.com")

      demographics = profile.demographic_insights

      assert is_nil(demographics.estimated_age_range)
      assert is_nil(demographics.estimated_gender)
      assert is_nil(demographics.estimated_location)
      assert demographics.languages == []
      assert demographics.interests == []
      assert demographics.professional_categories == []
    end
  end
end
