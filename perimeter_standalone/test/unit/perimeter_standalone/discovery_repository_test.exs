defmodule PerimeterStandalone.DiscoveryRepositoryTest do
  @moduledoc """
  Unit tests for DiscoveryRepository.

  Tests atomic persistence, retrieval, and listing operations.
  """

  use PerimeterStandalone.DataCase, async: true

  alias PerimeterStandalone.DiscoveryRepository

  # Note: The repository layer converts atoms to strings for Ecto,
  # but the persist_atomic function expects atom status values from the service layer.
  # The changeset casts status to string, so we must pass strings here.
  @valid_discovery %{
    discovery_id: "disc_repo_test_001",
    domain: "repo-test.example.com",
    status: "completed",
    started_at: DateTime.utc_now(),
    completed_at: DateTime.utc_now(),
    dns_analysis: %{a_records: ["1.2.3.4"], txt_records: ["v=spf1"]},
    tls_analysis: %{protocol_version: "TLSv1.3"},
    http_analysis: %{status_code: 200, headers: %{}},
    assets: [
      %{type: :dns, data: %{"a_records" => ["1.2.3.4"]}, confidence: 0.9},
      %{type: :tls, data: %{"protocol_version" => "TLSv1.3"}, confidence: 0.85}
    ]
  }

  describe "persist_atomic/1" do
    test "persists a complete discovery with assets" do
      assert {:ok, result} = DiscoveryRepository.persist_atomic(@valid_discovery)
      assert result.discovery_id == "disc_repo_test_001"
      assert result.domain == "repo-test.example.com"
      assert result.status == :completed
      assert length(result.assets) == 2
    end

    test "persists discovery without assets" do
      discovery = %{@valid_discovery | assets: [], discovery_id: "disc_repo_test_002"}
      assert {:ok, result} = DiscoveryRepository.persist_atomic(discovery)
      assert result.assets == []
    end

    test "persists failed discovery" do
      discovery = %{
        discovery_id: "disc_repo_test_003",
        domain: "failed.example.com",
        status: "failed",
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        error: "Network analysis failed: tls_timeout",
        dns_analysis: %{},
        tls_analysis: %{},
        http_analysis: %{},
        assets: []
      }

      assert {:ok, result} = DiscoveryRepository.persist_atomic(discovery)
      assert result.status == :failed
      assert result.error == "Network analysis failed: tls_timeout"
    end

    test "includes analysis data in persisted result" do
      assert {:ok, result} = DiscoveryRepository.persist_atomic(@valid_discovery)
      assert result.dns_analysis != %{}
      assert result.tls_analysis != %{}
      assert result.http_analysis != %{}
    end

    test "rejects duplicate discovery_id" do
      assert {:ok, _} = DiscoveryRepository.persist_atomic(@valid_discovery)

      assert {:error, _} = DiscoveryRepository.persist_atomic(@valid_discovery)
    end
  end

  describe "get_discovery/1" do
    test "retrieves existing discovery by ID" do
      {:ok, _} = DiscoveryRepository.persist_atomic(@valid_discovery)

      assert {:ok, result} = DiscoveryRepository.get_discovery("disc_repo_test_001")
      assert result.discovery_id == "disc_repo_test_001"
      assert result.domain == "repo-test.example.com"
    end

    test "returns error for non-existent discovery" do
      assert {:error, :not_found} = DiscoveryRepository.get_discovery("disc_nonexistent")
    end

    test "includes preloaded assets" do
      {:ok, _} = DiscoveryRepository.persist_atomic(@valid_discovery)

      {:ok, result} = DiscoveryRepository.get_discovery("disc_repo_test_001")
      assert is_list(result.assets)
      assert length(result.assets) == 2
    end

    test "converts asset types to atoms" do
      {:ok, _} = DiscoveryRepository.persist_atomic(@valid_discovery)

      {:ok, result} = DiscoveryRepository.get_discovery("disc_repo_test_001")
      types = Enum.map(result.assets, & &1.type)
      assert :dns in types
      assert :tls in types
    end
  end

  describe "list_completed_discoveries/2" do
    test "lists completed discoveries for a domain" do
      {:ok, _} = DiscoveryRepository.persist_atomic(@valid_discovery)

      {:ok, results} = DiscoveryRepository.list_completed_discoveries("repo-test.example.com")
      assert length(results) == 1
      assert hd(results).domain == "repo-test.example.com"
    end

    test "returns empty list for domain with no discoveries" do
      {:ok, results} = DiscoveryRepository.list_completed_discoveries("no-discoveries.example.com")
      assert results == []
    end

    test "excludes failed discoveries" do
      failed = %{
        discovery_id: "disc_repo_test_failed",
        domain: "filter-test.example.com",
        status: "failed",
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        error: "Failed",
        dns_analysis: %{},
        tls_analysis: %{},
        http_analysis: %{},
        assets: []
      }

      {:ok, _} = DiscoveryRepository.persist_atomic(failed)

      {:ok, results} = DiscoveryRepository.list_completed_discoveries("filter-test.example.com")
      assert results == []
    end

    test "respects limit option" do
      for i <- 1..3 do
        discovery = %{
          @valid_discovery |
          discovery_id: "disc_limit_#{i}",
          domain: "limit-test.example.com"
        }
        {:ok, _} = DiscoveryRepository.persist_atomic(discovery)
      end

      {:ok, results} = DiscoveryRepository.list_completed_discoveries("limit-test.example.com", limit: 2)
      assert length(results) == 2
    end

    test "orders by completed_at descending" do
      now = DateTime.utc_now()

      for i <- 1..3 do
        discovery = %{
          @valid_discovery |
          discovery_id: "disc_order_#{i}",
          domain: "order-test.example.com",
          completed_at: DateTime.add(now, i, :second)
        }
        {:ok, _} = DiscoveryRepository.persist_atomic(discovery)
      end

      {:ok, results} = DiscoveryRepository.list_completed_discoveries("order-test.example.com")
      completed_ats = Enum.map(results, & &1.completed_at)
      assert completed_ats == Enum.sort(completed_ats, {:desc, DateTime})
    end
  end
end
