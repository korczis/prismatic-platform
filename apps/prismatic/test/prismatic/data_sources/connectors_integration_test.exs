defmodule Prismatic.DataSources.ConnectorsIntegrationTest do
  @moduledoc """
  Integration tests for data source connectors.

  Tests verify that connectors:
  - Implement required callbacks correctly
  - Return properly structured data
  - Handle errors gracefully
  - Can be executed through the Registry
  """

  use ExUnit.Case, async: true

  alias Prismatic.DataSources.Connectors.{CzechAres, CzechJustice, CzechMedia, EmailValidator}
  alias Prismatic.DataSources.Registry, as: SourceRegistry

  describe "Connector implementations" do
    test "CzechAres implements Connector behaviour" do
      assert function_exported?(CzechAres, :fetch, 2)
      assert function_exported?(CzechAres, :validate_config, 1)
      assert function_exported?(CzechAres, :metadata, 0)
    end

    test "CzechJustice implements Connector behaviour" do
      assert function_exported?(CzechJustice, :fetch, 2)
      assert function_exported?(CzechJustice, :validate_config, 1)
      assert function_exported?(CzechJustice, :metadata, 0)
    end

    test "CzechMedia implements Connector behaviour" do
      assert function_exported?(CzechMedia, :fetch, 2)
      assert function_exported?(CzechMedia, :validate_config, 1)
      assert function_exported?(CzechMedia, :metadata, 0)
    end

    test "EmailValidator implements Connector behaviour" do
      assert function_exported?(EmailValidator, :fetch, 2)
      assert function_exported?(EmailValidator, :validate_config, 1)
      assert function_exported?(EmailValidator, :metadata, 0)
    end
  end

  describe "EmailValidator" do
    test "validates valid email format" do
      target = %{"email" => "test@example.com"}
      config = %{}

      assert {:ok, result} = EmailValidator.fetch(target, config)
      assert result.source == "email_validation"
      assert result.data.valid == true
      assert result.data.validation.syntax.valid == true
    end

    test "detects invalid email syntax - missing @" do
      target = %{"email" => "invalid-email"}
      config = %{}

      # Email without @ returns error immediately (fail-fast)
      assert {:error, :invalid_format} = EmailValidator.fetch(target, config)
    end

    test "detects invalid email syntax - bad format with @" do
      target = %{"email" => "@invalid.com"}
      config = %{}

      # Email with @ but invalid format returns success with valid: false
      assert {:ok, result} = EmailValidator.fetch(target, config)
      assert result.data.valid == false
      assert result.data.validation.syntax.valid == false
    end

    test "detects disposable email domains" do
      target = %{"email" => "test@tempmail.com"}
      config = %{}

      assert {:ok, result} = EmailValidator.fetch(target, config)
      assert result.data.metadata.is_disposable == true
      assert result.data.valid == false
    end

    test "detects free email providers" do
      target = %{"email" => "test@gmail.com"}
      config = %{}

      assert {:ok, result} = EmailValidator.fetch(target, config)
      assert result.data.metadata.is_free_provider == true
    end

    test "detects role-based accounts" do
      target = %{"email" => "admin@example.com"}
      config = %{}

      assert {:ok, result} = EmailValidator.fetch(target, config)
      assert result.data.metadata.is_role_account == true
    end

    test "returns error for missing email" do
      target = %{}
      config = %{}

      assert {:error, :missing_email} = EmailValidator.fetch(target, config)
    end
  end

  describe "CzechAres" do
    test "metadata returns correct structure" do
      metadata = CzechAres.metadata()

      assert metadata.name == "Czech ARES Business Registry"
      assert is_list(metadata.supported_targets)
      assert "ico" in metadata.supported_targets
      assert "company_name" in metadata.supported_targets
    end

    test "validate_config accepts empty config" do
      assert :ok = CzechAres.validate_config(%{})
    end

    test "validate_config accepts valid options" do
      config = %{
        "include_economic_activities" => true,
        "max_results" => 10
      }

      assert :ok = CzechAres.validate_config(config)
    end

    test "validate_config rejects invalid keys" do
      config = %{"invalid_key" => "value"}

      assert {:error, message} = CzechAres.validate_config(config)
      assert message =~ "Invalid config keys"
    end
  end

  describe "CzechJustice" do
    test "metadata returns correct structure" do
      metadata = CzechJustice.metadata()

      assert metadata.name == "Czech Business Registry (justice.cz)"
      assert is_list(metadata.supported_targets)
      assert "company_name" in metadata.supported_targets
      assert "ico" in metadata.supported_targets
    end

    test "validate_config requires search_fields" do
      assert {:error, message} = CzechJustice.validate_config(%{})
      assert message =~ "Missing required config"
    end

    test "validate_config accepts valid config" do
      config = %{"search_fields" => ["company_name"]}

      assert :ok = CzechJustice.validate_config(config)
    end
  end

  describe "CzechMedia" do
    test "metadata returns correct structure" do
      metadata = CzechMedia.metadata()

      assert metadata.name == "Czech Media Monitoring"
      assert is_list(metadata.supported_targets)
      assert "company_name" in metadata.supported_targets
    end

    test "validate_config accepts empty config" do
      assert :ok = CzechMedia.validate_config(%{})
    end

    test "validate_config accepts valid options" do
      config = %{
        "lookback_days" => 365,
        "sources" => ["idnes", "novinky"],
        "sentiment_analysis" => true,
        "max_results" => 100
      }

      assert :ok = CzechMedia.validate_config(config)
    end
  end

  describe "Registry integration" do
    setup do
      # Start Registry if not already started
      case GenServer.whereis(SourceRegistry) do
        nil -> {:ok, _pid} = SourceRegistry.start_link()
        _pid -> :ok
      end

      :ok
    end

    test "can retrieve czech_ares from registry" do
      assert {:ok, CzechAres} = SourceRegistry.get("czech_ares")
    end

    test "can retrieve czech_justice from registry" do
      assert {:ok, CzechJustice} = SourceRegistry.get("czech_justice")
    end

    test "can retrieve czech_media from registry" do
      assert {:ok, CzechMedia} = SourceRegistry.get("czech_media")
    end

    test "can retrieve email_validation from registry" do
      assert {:ok, EmailValidator} = SourceRegistry.get("email_validation")
    end

    test "returns error for non-existent connector" do
      assert {:error, :not_found} = SourceRegistry.get("nonexistent")
    end

    test "can execute email_validation through registry" do
      target = %{"email" => "test@example.com"}
      config = %{}

      assert {:ok, result} = SourceRegistry.execute("email_validation", target, config)
      assert result.source == "email_validation"
      assert is_map(result.data)
    end

    test "lists all registered connectors" do
      connectors = SourceRegistry.list()

      assert is_list(connectors)
      assert "czech_ares" in connectors
      assert "czech_justice" in connectors
      assert "czech_media" in connectors
      assert "email_validation" in connectors
    end

    test "lists connectors with metadata" do
      connectors = SourceRegistry.list_with_metadata()

      assert is_list(connectors)

      czech_ares =
        Enum.find(connectors, fn c -> c.name == "czech_ares" end)

      assert czech_ares
      assert czech_ares.module == CzechAres
      assert is_map(czech_ares.metadata)
    end
  end

  describe "Investigation workflow integration" do
    test "connectors return expected structure for orchestrator" do
      # Email validation (quickest to test)
      target = %{"email" => "test@example.com"}

      assert {:ok, result} = EmailValidator.fetch(target, %{})

      # Verify structure expected by orchestrator
      assert is_binary(result.source)
      assert is_map(result.target)
      assert is_map(result.data)
      assert %DateTime{} = result.fetched_at
      assert is_float(result.confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "all connectors have consistent response structure" do
      # Test with EmailValidator as it doesn't require external API calls
      target = %{"email" => "test@example.com"}
      {:ok, result} = EmailValidator.fetch(target, %{})

      # Common fields required by orchestrator
      required_fields = [:source, :target, :data, :fetched_at, :confidence]

      Enum.each(required_fields, fn field ->
        assert Map.has_key?(result, field),
               "Connector response missing required field: #{field}"
      end)
    end
  end
end
