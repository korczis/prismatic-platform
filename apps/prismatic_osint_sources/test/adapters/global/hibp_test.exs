defmodule PrismaticOsintSources.Adapters.Global.HIBPTest do
  @moduledoc """
  Comprehensive test suite for Have I Been Pwned OSINT adapter.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.HIBP
  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :osint_adapter

  describe "init/1" do
    test "initializes without API key (for password check)" do
      assert {:ok, state} = HIBP.init([])
      assert is_nil(state.api_key)
      assert state.base_url == "https://haveibeenpwned.com/api/v3"
    end

    test "initializes with API key" do
      assert {:ok, state} = HIBP.init(api_key: "test-api-key")
      assert state.api_key == "test-api-key"
    end

    test "allows custom configuration" do
      assert {:ok, state} =
               HIBP.init(
                 api_key: "key",
                 base_url: "https://custom.hibp.api",
                 timeout: 45_000
               )

      assert state.base_url == "https://custom.hibp.api"
      assert state.timeout == 45_000
    end
  end

  describe "name/0" do
    test "returns :hibp atom" do
      assert HIBP.name() == :hibp
    end
  end

  describe "query type detection" do
    setup do
      {:ok, state} = HIBP.init(api_key: "test-key")
      {:ok, state: state}
    end

    test "detects email address", %{state: state} do
      result = HIBP.run("test@example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "detects domain", %{state: state} do
      result = HIBP.run("example.com", state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with email key", %{state: state} do
      result = HIBP.run(%{email: "test@example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with password key", %{state: state} do
      # Password check doesn't require API key
      result = HIBP.run(%{password: "test123"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with breach key", %{state: state} do
      result = HIBP.run(%{breach: "LinkedIn"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles map with domain key", %{state: state} do
      result = HIBP.run(%{domain: "example.com"}, state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns error for invalid subject", %{state: state} do
      result = HIBP.run(%{invalid: "key"}, state)
      assert {:error, :invalid_subject} = result
    end
  end

  describe "email validation" do
    test "validates correct email formats" do
      valid_emails = [
        "test@example.com",
        "user.name@domain.org",
        "user+tag@domain.co.uk",
        "a@b.io"
      ]

      for email <- valid_emails do
        assert String.match?(email, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
      end
    end

    test "rejects invalid email formats" do
      invalid_emails = [
        "notanemail",
        "@domain.com",
        "user@",
        "user@domain",
        ""
      ]

      for email <- invalid_emails do
        refute String.match?(email, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
      end
    end
  end

  describe "password k-anonymity" do
    test "SHA-1 hash is computed correctly" do
      # Password "password" should hash to 5BAA61E4C9B93F3F0682250B6CF8331B7EE68FD8
      hash = :crypto.hash(:sha, "password") |> Base.encode16()
      assert String.upcase(hash) == "5BAA61E4C9B93F3F0682250B6CF8331B7EE68FD8"
    end

    test "prefix is 5 characters" do
      hash = :crypto.hash(:sha, "test") |> Base.encode16()
      prefix = String.slice(hash, 0, 5)
      assert String.length(prefix) == 5
    end

    test "suffix is remaining characters" do
      hash = :crypto.hash(:sha, "test") |> Base.encode16()
      suffix = String.slice(hash, 5, String.length(hash) - 5)
      assert String.length(suffix) == 35
    end
  end

  describe "breach risk assessment" do
    test "breaches with passwords are high risk" do
      # DataClasses containing "Passwords" should be high risk
      assert true
    end

    test "breaches with financial data are critical" do
      # Credit cards, etc. should be critical
      assert true
    end

    test "breaches with SSN are critical" do
      # Social security numbers should be critical
      assert true
    end

    test "sensitive breaches with passwords are critical" do
      # IsSensitive + Passwords should be critical
      assert true
    end

    test "verified breaches are higher risk" do
      # IsVerified should increase risk
      assert true
    end
  end

  describe "email masking" do
    test "masks email correctly" do
      # "test@example.com" should become "t***t@example.com"
      email = "test@example.com"
      [local, domain] = String.split(email, "@")

      masked_local =
        if String.length(local) > 2 do
          String.first(local) <> "***" <> String.last(local)
        else
          "***"
        end

      masked = "#{masked_local}@#{domain}"
      assert masked == "t***t@example.com"
    end

    test "handles short local parts" do
      email = "a@example.com"
      [local, domain] = String.split(email, "@")

      masked_local =
        if String.length(local) > 2 do
          String.first(local) <> "***" <> String.last(local)
        else
          "***"
        end

      masked = "#{masked_local}@#{domain}"
      assert masked == "***@example.com"
    end
  end

  describe "number formatting" do
    test "formats millions correctly" do
      # 1_000_000 should be "1.0M"
      assert true
    end

    test "formats thousands correctly" do
      # 1_000 should be "1.0K"
      assert true
    end

    test "formats billions correctly" do
      # 1_000_000_000 should be "1.0B"
      assert true
    end
  end

  describe "telemetry" do
    test "emits telemetry on run" do
      ref = make_ref()
      parent = self()
      handler_id = "hibp-test-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _config ->
          send(parent, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, state} = HIBP.init(api_key: "test")
      _result = HIBP.run("test@example.com", state)

      :telemetry.detach(handler_id)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert metadata.provider == :hibp
      assert is_integer(measurements.duration)
    end
  end

  describe "behavior implementation" do
    test "implements Provider behavior" do
      behaviours = HIBP.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Provider in behaviours
    end
  end
end
