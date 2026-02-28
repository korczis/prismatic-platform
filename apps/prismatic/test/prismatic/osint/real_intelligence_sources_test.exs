defmodule Prismatic.OSINT.RealIntelligenceSourcesTest do
  @moduledoc """
  Tests for Real Intelligence Sources integration.

  These tests verify that the Golden Path Investigation is correctly
  connected to real OSINT intelligence sources.
  """

  use ExUnit.Case, async: false

  alias Prismatic.OSINT.RealIntelligenceSources

  @moduletag :integration
  @moduletag :osint

  describe "check_source_availability/0" do
    test "returns map of available sources" do
      sources = RealIntelligenceSources.check_source_availability()

      assert is_map(sources)
      assert Map.has_key?(sources, :hibp)
      assert Map.has_key?(sources, :ares)
      assert Map.has_key?(sources, :justice)
      assert Map.has_key?(sources, :dns)

      # ARES and DNS are always available (public APIs)
      assert sources.ares == true
      assert sources.dns == true
    end
  end

  describe "supported_types/0" do
    test "returns list of supported identifier types" do
      types = RealIntelligenceSources.supported_types()

      assert is_list(types)
      assert :email in types
      assert :ico in types
      assert :domain in types
      assert :ip in types
      assert :phone in types
      assert :person in types
    end
  end

  describe "gather_intelligence/3 - Email" do
    @tag timeout: 60_000
    test "gathers intelligence for valid email" do
      result =
        RealIntelligenceSources.gather_intelligence(
          "test@gmail.com",
          :email,
          timeout: 30_000
        )

      assert {:ok, intel} = result
      assert intel.identifier == "test@gmail.com"
      assert intel.identifier_type == :email
      assert is_struct(intel.gathered_at, DateTime)
      assert is_list(intel.sources_queried)
      assert is_map(intel.intelligence)
      assert is_float(intel.confidence)

      # Check email intelligence structure
      email_intel = intel.intelligence.email
      assert email_intel.address == "test@gmail.com"
      assert email_intel.domain == "gmail.com"
      assert is_map(email_intel.validation)

      # Check risk assessment
      risk = intel.intelligence.risk
      assert is_float(risk.score)
      assert risk.level in [:minimal, :low, :medium, :high, :critical]
      assert is_list(risk.factors)
    end

    @tag timeout: 60_000
    test "validates email and returns validation data" do
      {:ok, intel} =
        RealIntelligenceSources.gather_intelligence(
          "test@example.com",
          :email
        )

      validation = intel.intelligence.email.validation
      assert is_boolean(validation.valid_format)
      # example.com is reserved, MX records may or may not exist
      assert Map.has_key?(validation, :mx_records)
    end

    test "detects free email providers" do
      {:ok, intel} =
        RealIntelligenceSources.gather_intelligence(
          "test@gmail.com",
          :email
        )

      assert intel.intelligence.email.validation.is_free_provider == true
    end

    test "handles invalid email format" do
      result =
        RealIntelligenceSources.gather_intelligence(
          "not-an-email",
          :email
        )

      # May return error or result with lower confidence
      case result do
        {:ok, intel} ->
          # Even if it succeeds, validation data should reflect invalid format
          assert intel.intelligence.email.validation.valid_format == false

        {:error, _reason} ->
          # Error is also acceptable for invalid email
          assert true
      end
    end
  end

  describe "gather_intelligence/3 - ICO (Czech Business)" do
    @tag timeout: 60_000
    @tag :external_api
    test "gathers intelligence for valid Czech ICO" do
      # Use a real Czech company ICO (Skoda Auto)
      result =
        RealIntelligenceSources.gather_intelligence(
          "00177041",
          :ico,
          timeout: 30_000
        )

      assert {:ok, intel} = result
      assert intel.identifier == "00177041"
      assert intel.identifier_type == :ico
      assert is_list(intel.sources_queried)
      assert :ares in intel.sources_queried

      # Check business intelligence structure
      business_intel = intel.intelligence.business
      assert business_intel.ico == "00177041"
      # Should have company name from ARES
      assert is_binary(business_intel.name) or is_nil(business_intel.name)

      # Check legal intelligence
      legal_intel = intel.intelligence.legal
      assert Map.has_key?(legal_intel, :has_insolvency_record)
      assert Map.has_key?(legal_intel, :is_active)
    end

    @tag timeout: 60_000
    @tag :external_api
    test "returns not_found for non-existent ICO" do
      {:ok, intel} =
        RealIntelligenceSources.gather_intelligence(
          "99999999",
          :ico
        )

      # Should have low confidence for non-existent company
      assert intel.confidence <= 0.5
    end
  end

  describe "gather_intelligence/3 - Domain" do
    @tag timeout: 60_000
    test "gathers DNS intelligence for domain" do
      {:ok, intel} =
        RealIntelligenceSources.gather_intelligence(
          "google.com",
          :domain,
          timeout: 30_000
        )

      assert intel.identifier == "google.com"
      assert intel.identifier_type == :domain

      domain_intel = intel.intelligence.domain
      assert domain_intel.name == "google.com"
      assert is_map(domain_intel.dns)

      # Google should have proper DNS records
      dns = domain_intel.dns
      assert is_list(dns.nameservers)
      assert !Enum.empty?(dns.nameservers)
      assert dns.has_spf == true
    end

    @tag timeout: 60_000
    test "detects email security records" do
      {:ok, intel} =
        RealIntelligenceSources.gather_intelligence(
          "gmail.com",
          :domain
        )

      dns = intel.intelligence.domain.dns
      assert dns.has_spf == true
      assert dns.has_dkim == true
    end
  end

  describe "gather_intelligence/3 - Skip Sources" do
    test "respects skip_sources option" do
      {:ok, intel} =
        RealIntelligenceSources.gather_intelligence(
          "test@example.com",
          :email,
          skip_sources: [:hibp]
        )

      # HIBP should not be in sources if skipped
      refute :hibp in intel.sources_queried
    end
  end

  describe "gather_intelligence/3 - Edge Cases" do
    test "handles unsupported identifier type" do
      result =
        RealIntelligenceSources.gather_intelligence(
          "some-value",
          :unknown_type
        )

      assert {:error, {:unsupported_identifier_type, :unknown_type}} = result
    end

    test "includes duration in response" do
      {:ok, intel} =
        RealIntelligenceSources.gather_intelligence(
          "test@example.com",
          :email
        )

      assert is_integer(intel.duration_ms)
      assert intel.duration_ms >= 0
    end

    test "metadata indicates real data" do
      {:ok, intel} =
        RealIntelligenceSources.gather_intelligence(
          "test@example.com",
          :email
        )

      assert intel.metadata.real_data == true
    end
  end

  describe "IP Intelligence (Stub)" do
    test "returns stub response for IP" do
      {:ok, intel} =
        RealIntelligenceSources.gather_intelligence(
          "8.8.8.8",
          :ip
        )

      assert intel.identifier == "8.8.8.8"
      assert intel.identifier_type == :ip
      assert intel.metadata.stub == true
      assert intel.confidence < 0.2
    end
  end

  describe "Phone Intelligence (Stub)" do
    test "returns stub response for phone" do
      {:ok, intel} =
        RealIntelligenceSources.gather_intelligence(
          "+420123456789",
          :phone
        )

      assert intel.identifier == "+420123456789"
      assert intel.identifier_type == :phone
      assert intel.metadata.stub == true
    end
  end
end
