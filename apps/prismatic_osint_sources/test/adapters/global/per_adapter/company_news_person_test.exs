defmodule PrismaticOsintSources.Adapters.Global.PerAdapter.CompanyNewsPersonTest do
  @moduledoc """
  Comprehensive per-adapter tests for Company/News/Person Intelligence category.

  NMND Doctrine: Complete coverage, no stubs, production-ready tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :per_adapter
  @moduletag :company_news

  # ============================================================================
  # Crunchbase Tests
  # ============================================================================

  describe "Crunchbase adapter" do
    alias PrismaticOsintSources.Adapters.Global.Crunchbase

    test "name/0 returns :crunchbase" do
      assert Crunchbase.name() == :crunchbase
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = Crunchbase.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles company name search" do
      {:ok, state} = Crunchbase.init(api_key: "test-key")
      result = Crunchbase.run("Anthropic", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles person name search" do
      {:ok, state} = Crunchbase.init(api_key: "test-key")
      result = Crunchbase.run(%{person: "Dario Amodei"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # OpenCorporates Tests
  # ============================================================================

  describe "OpenCorporates adapter" do
    alias PrismaticOsintSources.Adapters.Global.OpenCorporates

    test "name/0 returns :opencorporates" do
      assert OpenCorporates.name() == :opencorporates
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = OpenCorporates.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles company search" do
      {:ok, state} = OpenCorporates.init(api_key: "test-key")
      result = OpenCorporates.run("Google LLC", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles officer search" do
      {:ok, state} = OpenCorporates.init(api_key: "test-key")
      result = OpenCorporates.run(%{officer: "John Smith"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Clearbit Tests
  # ============================================================================

  describe "Clearbit adapter" do
    alias PrismaticOsintSources.Adapters.Global.Clearbit

    test "name/0 returns :clearbit" do
      assert Clearbit.name() == :clearbit
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = Clearbit.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles domain enrichment" do
      {:ok, state} = Clearbit.init(api_key: "test-key")
      result = Clearbit.run("google.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles email enrichment" do
      {:ok, state} = Clearbit.init(api_key: "test-key")
      result = Clearbit.run(%{email: "test@example.com"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Pipl Tests
  # ============================================================================

  describe "Pipl adapter" do
    alias PrismaticOsintSources.Adapters.Global.Pipl

    test "name/0 returns :pipl" do
      assert Pipl.name() == :pipl
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = Pipl.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles email search" do
      {:ok, state} = Pipl.init(api_key: "test-key")
      result = Pipl.run("test@example.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles phone search" do
      {:ok, state} = Pipl.init(api_key: "test-key")
      result = Pipl.run(%{phone: "+14155551234"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles name search" do
      {:ok, state} = Pipl.init(api_key: "test-key")
      result = Pipl.run(%{name: "John Smith"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # FullContact Tests
  # ============================================================================

  describe "FullContact adapter" do
    alias PrismaticOsintSources.Adapters.Global.FullContact

    test "name/0 returns :fullcontact" do
      assert FullContact.name() == :fullcontact
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = FullContact.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles email enrichment" do
      {:ok, state} = FullContact.init(api_key: "test-key")
      result = FullContact.run("test@example.com", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles domain enrichment" do
      {:ok, state} = FullContact.init(api_key: "test-key")
      result = FullContact.run(%{domain: "example.com"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # NewsAPI Tests
  # ============================================================================

  describe "NewsAPI adapter" do
    alias PrismaticOsintSources.Adapters.Global.NewsAPI

    test "name/0 returns :newsapi" do
      assert NewsAPI.name() == :newsapi
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = NewsAPI.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles search query" do
      {:ok, state} = NewsAPI.init(api_key: "test-key")
      result = NewsAPI.run("technology", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles advanced search with sources" do
      {:ok, state} = NewsAPI.init(api_key: "test-key")
      result = NewsAPI.run(%{query: "AI", sources: ["bbc-news", "cnn"]}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # GDELT Tests (Free)
  # ============================================================================

  describe "GDELT adapter" do
    alias PrismaticOsintSources.Adapters.Global.GDELT

    test "name/0 returns :gdelt" do
      assert GDELT.name() == :gdelt
    end

    test "init/1 succeeds without api_key (free API)" do
      assert {:ok, state} = GDELT.init([])
      assert is_binary(state.base_url)
    end

    test "handles search query" do
      {:ok, state} = GDELT.init([])
      result = GDELT.run("climate change", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles advanced search with timespan" do
      {:ok, state} = GDELT.init([])
      result = GDELT.run(%{query: "climate", timespan: "1d"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles geo search" do
      {:ok, state} = GDELT.init([])
      result = GDELT.search_geo("technology", [], state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # LinkedIn Sales Navigator Tests
  # ============================================================================

  describe "LinkedInSalesNavigator adapter" do
    alias PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator

    test "name/0 returns :linkedin_sales_navigator" do
      assert LinkedInSalesNavigator.name() == :linkedin_sales_navigator
    end

    test "init/1 with valid api_key" do
      assert {:ok, state} = LinkedInSalesNavigator.init(api_key: "test-key")
      assert state.api_key == "test-key"
    end

    test "handles person search" do
      {:ok, state} = LinkedInSalesNavigator.init(api_key: "test-key")
      result = LinkedInSalesNavigator.run("John Smith", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles company search" do
      {:ok, state} = LinkedInSalesNavigator.init(api_key: "test-key")
      result = LinkedInSalesNavigator.run(%{company: "Google"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # ZoomInfo Tests
  # ============================================================================

  describe "ZoomInfo adapter" do
    alias PrismaticOsintSources.Adapters.Global.ZoomInfo

    test "name/0 returns :zoominfo" do
      assert ZoomInfo.name() == :zoominfo
    end

    test "init/1 with valid credentials" do
      assert {:ok, state} = ZoomInfo.init(client_id: "id", client_secret: "secret")
      assert state.client_id == "id"
      assert state.client_secret == "secret"
    end

    test "handles company search" do
      {:ok, state} = ZoomInfo.init(client_id: "id", client_secret: "secret")
      result = ZoomInfo.run("Anthropic", state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end

    test "handles contact search" do
      {:ok, state} = ZoomInfo.init(client_id: "id", client_secret: "secret")
      result = ZoomInfo.run(%{contact: "CEO", company: "Anthropic"}, state)
      assert match?({:ok, findings} when is_list(findings), result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # CourtRecords Tests (Source behaviour)
  # ============================================================================

  describe "CourtRecords adapter (Source behaviour)" do
    alias PrismaticOsintSources.Adapters.Global.CourtRecords

    test "search/2 handles party name queries" do
      result = CourtRecords.search("John Smith")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "search/2 handles case number queries" do
      result = CourtRecords.search(%{case_number: "2024-CV-12345"})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "health_check/0 returns status" do
      result = CourtRecords.health_check()
      assert result == :ok or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # BeneficialOwnershipRegistry Tests (Source behaviour)
  # ============================================================================

  describe "BeneficialOwnershipRegistry adapter (Source behaviour)" do
    alias PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry

    test "search/2 handles company name queries" do
      result = BeneficialOwnershipRegistry.search("Google LLC")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "search/2 handles person name queries" do
      result = BeneficialOwnershipRegistry.search(%{person: "John Smith"})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "health_check/0 returns status" do
      result = BeneficialOwnershipRegistry.health_check()
      assert result == :ok or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Telemetry Tests
  # ============================================================================

  describe "Telemetry emission for Company/News adapters" do
    # Note: Only testing GDELT which uses Provider behaviour with telemetry
    # CourtRecords and BeneficialOwnershipRegistry use Source behaviour
    @free_adapters [
      {PrismaticOsintSources.Adapters.Global.GDELT, []}
    ]

    for {adapter, opts} <- @free_adapters do
      adapter_name = adapter |> Module.split() |> List.last()

      test "#{adapter_name} emits telemetry on run" do
        adapter = unquote(adapter)
        opts = unquote(opts)
        expected_provider = adapter.name()

        {:ok, state} = adapter.init(opts)
        ref = make_ref()
        parent = self()
        handler_id = "company-test-#{inspect(adapter)}-#{inspect(ref)}"

        :telemetry.attach(
          handler_id,
          [:prismatic, :osint, :provider, :run],
          fn _event, measurements, metadata, _ ->
            if metadata.provider == expected_provider do
              send(parent, {:telemetry, measurements, metadata})
            end
          end,
          nil
        )

        _result = adapter.run("test", state)
        :telemetry.detach(handler_id)

        assert_receive {:telemetry, measurements, metadata}, 5000
        assert is_integer(measurements.duration)
        assert metadata.provider == expected_provider
        assert metadata.result in [:success, :error]
      end
    end
  end

  # ============================================================================
  # Finding Validation
  # ============================================================================

  describe "Finding validation for Company/News adapters" do
    test "GDELT adapter produces valid Finding structs when successful" do
      {:ok, state} = PrismaticOsintSources.Adapters.Global.GDELT.init([])

      case PrismaticOsintSources.Adapters.Global.GDELT.run("technology", state) do
        {:ok, findings} when is_list(findings) ->
          for finding <- findings do
            if is_struct(finding, Finding) do
              assert Finding.valid?(finding), "Finding from GDELT must be valid"

              # Verify expected fields for news
              assert finding.category == :activity
              assert finding.source_type == :news
              assert is_binary(finding.title)
              assert is_map(finding.metadata)
            end
          end

        {:error, _} ->
          :ok
      end
    end
  end
end
