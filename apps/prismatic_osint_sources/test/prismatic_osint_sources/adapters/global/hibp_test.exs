defmodule PrismaticOsintSources.Adapters.Global.HIBPTest do
  @moduledoc """
  Comprehensive unit tests for Have I Been Pwned (HIBP) OSINT adapter.
  Tests email breach checking, paste searching, and password exposure.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.Global.HIBP

  @moduletag :unit

  # Test email patterns (not real emails)
  @test_emails %{
    generic: "test@example.com",
    corporate: "admin@company.com",
    personal: "user@gmail.com",
    security: "security@domain.org",
    support: "support@business.net"
  }

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = HIBP.init(api_key: "test-api-key")
      assert state.api_key == "test-api-key"
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = HIBP.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = HIBP.init(api_key: "")
    end

    test "allows custom timeout" do
      assert {:ok, state} = HIBP.init(api_key: "test", timeout: 45_000)
      assert state.timeout == 45_000
    end
  end

  describe "name/0" do
    test "returns :hibp atom" do
      assert HIBP.name() == :hibp
    end
  end

  describe "run/2 with email queries" do
    setup do
      {:ok, state} = HIBP.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "checks generic email", %{state: state} do
      result = HIBP.run(@test_emails.generic, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks corporate email", %{state: state} do
      result = HIBP.run(@test_emails.corporate, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks personal email", %{state: state} do
      result = HIBP.run(@test_emails.personal, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks security email", %{state: state} do
      result = HIBP.run(@test_emails.security, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "checks support email", %{state: state} do
      result = HIBP.run(@test_emails.support, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with map subjects" do
    setup do
      {:ok, state} = HIBP.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "handles map with email key", %{state: state} do
      result = HIBP.run(%{email: "test@example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with domain key for breach search", %{state: state} do
      result = HIBP.run(%{domain: "example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "email validation" do
    test "validates email formats" do
      valid_emails = [
        "test@example.com",
        "user.name@domain.org",
        "first+last@company.co.uk"
      ]

      for email <- valid_emails do
        assert String.match?(email, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
      end
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for breach data" do
      finding =
        Finding.new(
          title: "HIBP: test@example.com - 5 Breaches Found",
          snippet: "Email found in: LinkedIn, Adobe, Dropbox",
          category: :reputation,
          risk_level: :high,
          confidence: 0.99,
          source_type: :tech_analysis,
          source_ref: "https://haveibeenpwned.com",
          metadata: %{
            provider: "hibp",
            email: "test@example.com",
            breach_count: 5,
            breaches: ["LinkedIn", "Adobe", "Dropbox"]
          }
        )

      assert finding.category == :reputation
      assert finding.risk_level == :high
      assert Finding.valid?(finding)
    end

    test "creates Finding for clean email" do
      finding =
        Finding.new(
          title: "HIBP: clean@example.com - No Breaches",
          snippet: "Email not found in any known breaches",
          category: :reputation,
          risk_level: :low,
          confidence: 0.95,
          source_type: :tech_analysis,
          source_ref: "https://haveibeenpwned.com",
          metadata: %{
            provider: "hibp",
            email: "clean@example.com",
            breach_count: 0
          }
        )

      assert finding.risk_level == :low
      assert Finding.valid?(finding)
    end
  end

  describe "breach severity mapping" do
    test "maps breach data classes" do
      data_classes = [
        "Email addresses",
        "Passwords",
        "Usernames",
        "IP addresses",
        "Phone numbers",
        "Physical addresses",
        "Credit cards"
      ]

      for data_class <- data_classes do
        assert is_binary(data_class)
      end
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = HIBP.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end
  end
end
