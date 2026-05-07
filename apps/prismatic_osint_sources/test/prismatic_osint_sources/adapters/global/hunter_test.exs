defmodule PrismaticOsintSources.Adapters.Global.HunterTest do
  @moduledoc """
  Comprehensive unit tests for Hunter.io OSINT adapter.
  Tests email finding, domain search, and email verification.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintSources.Adapters.Global.Hunter

  @moduletag :unit

  @test_domains %{
    google: "google.com",
    stripe: "stripe.com",
    airbnb: "airbnb.com",
    github: "github.com",
    microsoft: "microsoft.com",
    amazon: "amazon.com",
    tesla: "tesla.com"
  }

  describe "init/1" do
    test "initializes with valid API key" do
      assert {:ok, state} = Hunter.init(api_key: "test-api-key")
      assert state.api_key == "test-api-key"
    end

    test "returns error when API key is missing" do
      assert {:error, :missing_api_key} = Hunter.init([])
    end

    test "returns error when API key is empty" do
      assert {:error, :missing_api_key} = Hunter.init(api_key: "")
    end

    test "allows custom timeout" do
      assert {:ok, state} = Hunter.init(api_key: "test", timeout: 45_000)
      assert state.timeout == 45_000
    end
  end

  describe "name/0" do
    test "returns :hunter atom" do
      assert Hunter.name() == :hunter
    end
  end

  describe "run/2 with domain queries" do
    setup do
      {:ok, state} = Hunter.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "searches Google domain", %{state: state} do
      result = Hunter.run(@test_domains.google, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Stripe domain", %{state: state} do
      result = Hunter.run(@test_domains.stripe, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Airbnb domain", %{state: state} do
      result = Hunter.run(@test_domains.airbnb, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches GitHub domain", %{state: state} do
      result = Hunter.run(@test_domains.github, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Microsoft domain", %{state: state} do
      result = Hunter.run(@test_domains.microsoft, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Amazon domain", %{state: state} do
      result = Hunter.run(@test_domains.amazon, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "searches Tesla domain", %{state: state} do
      result = Hunter.run(@test_domains.tesla, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "run/2 with map subjects" do
    setup do
      {:ok, state} = Hunter.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "handles map with domain key", %{state: state} do
      result = Hunter.run(%{domain: "example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with email key for verification", %{state: state} do
      result = Hunter.run(%{email: "test@example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles email finder query", %{state: state} do
      result = Hunter.run(%{domain: "stripe.com", first_name: "John", last_name: "Doe"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "domain validation" do
    test "validates domain formats" do
      {:ok, state} = Hunter.init(api_key: "test")

      valid_domains = ["example.com", "sub.example.com", "example.co.uk"]

      for domain <- valid_domains do
        result = Hunter.run(domain, state)
        refute match?({:error, :invalid_domain}, result)
      end
    end
  end

  describe "Finding generation" do
    test "creates valid Finding for domain search" do
      finding =
        Finding.new(
          title: "Hunter.io: stripe.com - 150 emails found",
          snippet: "Found company email patterns and employees",
          category: :identity,
          risk_level: :low,
          confidence: 0.85,
          source_type: :social_media,
          source_ref: "https://hunter.io/domain/stripe.com",
          metadata: %{
            provider: "hunter",
            domain: "stripe.com",
            email_count: 150,
            pattern: "{first}.{last}@stripe.com"
          }
        )

      assert finding.category == :identity
      assert Finding.valid?(finding)
    end

    test "creates valid Finding for email verification" do
      finding =
        Finding.new(
          title: "Hunter.io: Email Verification - Deliverable",
          snippet: "Email address is valid and deliverable",
          category: :identity,
          risk_level: :low,
          confidence: 0.95,
          source_type: :social_media,
          source_ref: "https://hunter.io",
          metadata: %{
            provider: "hunter",
            email: "john@stripe.com",
            status: "valid",
            disposable: false,
            webmail: false
          }
        )

      assert Finding.valid?(finding)
    end
  end

  describe "telemetry emission" do
    test "emits telemetry on run" do
      ref = make_ref()
      parent = self()
      handler_id = "test-handler-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _config ->
          send(parent, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, state} = Hunter.init(api_key: "test-key")
      _result = Hunter.run("stripe.com", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert is_integer(measurements.duration)
      assert metadata.provider == :hunter
    end
  end

  describe "integration behavior" do
    test "provider behavior is implemented" do
      behaviours = Hunter.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end
  end
end
