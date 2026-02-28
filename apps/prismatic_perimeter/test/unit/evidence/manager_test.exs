defmodule PrismaticPerimeter.Evidence.ManagerTest do
  @moduledoc """
  Unit tests for PrismaticPerimeter.Evidence.Manager module.

  Tests cover:
  - Evidence collection (collect/1)
  - Evidence retrieval (get/1)
  - Evidence querying with filters (query/1)
  - Evidence verification (verify/1)
  - Status transitions (seal/2, archive/2)
  - Evidence package export (export_package/2)
  - Statistics (stats/0)
  - Health check
  - Module contract verification
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeter.Evidence.Manager
  alias PrismaticPerimeter.Evidence.ChainOfCustody

  setup do
    # Start ChainOfCustody first (Manager depends on it)
    case GenServer.whereis(ChainOfCustody) do
      nil -> :ok
      pid ->
        GenServer.stop(pid, :normal, 5_000)
        Process.sleep(50)
    end

    {:ok, coc_pid} = ChainOfCustody.start_link([])

    # Start Manager
    case GenServer.whereis(Manager) do
      nil -> :ok
      pid ->
        GenServer.stop(pid, :normal, 5_000)
        Process.sleep(50)
    end

    {:ok, mgr_pid} = Manager.start_link([])

    on_exit(fn ->
      if Process.alive?(mgr_pid), do: GenServer.stop(mgr_pid, :normal, 5_000)
      if Process.alive?(coc_pid), do: GenServer.stop(coc_pid, :normal, 5_000)
    end)

    :ok
  end

  # ==========================================================================
  # Module Contract
  # ==========================================================================

  describe "module contract" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(Manager)
    end

    test "exports start_link/1" do
      assert function_exported?(Manager, :start_link, 1)
    end

    test "exports collect/1" do
      assert function_exported?(Manager, :collect, 1)
    end

    test "exports get/1" do
      assert function_exported?(Manager, :get, 1)
    end

    test "exports verify/1" do
      assert function_exported?(Manager, :verify, 1)
    end

    test "exports seal/2" do
      assert function_exported?(Manager, :seal, 2)
    end

    test "exports archive/2" do
      assert function_exported?(Manager, :archive, 2)
    end

    test "exports stats/0" do
      assert function_exported?(Manager, :stats, 0)
    end

    test "exports health_check/0" do
      assert function_exported?(Manager, :health_check, 0)
    end
  end

  # ==========================================================================
  # collect/1
  # ==========================================================================

  describe "collect/1" do
    test "collects evidence with valid request" do
      request = build_collection_request()

      {:ok, evidence} = Manager.collect(request)

      assert is_binary(evidence.id)
      assert String.starts_with?(evidence.id, "ev_")
      assert evidence.category == :dns_discovery
      assert evidence.domain == "example.com"
      assert evidence.status == :collected
      assert evidence.collector == "system"
      assert evidence.source == :security_trails
      assert is_binary(evidence.hash)
      assert %DateTime{} = evidence.collected_at
    end

    test "generates unique evidence IDs" do
      {:ok, ev1} = Manager.collect(build_collection_request())
      {:ok, ev2} = Manager.collect(build_collection_request())

      assert ev1.id != ev2.id
    end

    test "computes SHA-256 hash of data" do
      {:ok, evidence} = Manager.collect(build_collection_request())

      # SHA-256 hex-encoded is 64 characters
      assert String.length(evidence.hash) == 64
      assert Regex.match?(~r/^[0-9a-f]+$/, evidence.hash)
    end

    test "returns error for missing domain" do
      request = %{category: :dns_discovery, source: :scanner, collector: "system", data: %{}}
      assert {:error, :missing_domain} = Manager.collect(request)
    end

    test "returns error for missing category" do
      request = %{domain: "example.com", source: :scanner, collector: "system", data: %{}}
      assert {:error, :missing_category} = Manager.collect(request)
    end

    test "returns error for missing source" do
      request = %{domain: "example.com", category: :dns_discovery, collector: "system", data: %{}}
      assert {:error, :missing_source} = Manager.collect(request)
    end

    test "returns error for missing collector" do
      request = %{domain: "example.com", category: :dns_discovery, source: :scanner, data: %{}}
      assert {:error, :missing_collector} = Manager.collect(request)
    end

    test "returns error for invalid category" do
      request = %{
        domain: "example.com",
        category: :invalid_category,
        source: :scanner,
        collector: "system",
        data: %{}
      }

      assert {:error, :invalid_category} = Manager.collect(request)
    end

    test "stores metadata if provided" do
      request = build_collection_request(metadata: %{scan_type: "full"})
      {:ok, evidence} = Manager.collect(request)

      assert evidence.metadata == %{scan_type: "full"}
    end
  end

  # ==========================================================================
  # get/1
  # ==========================================================================

  describe "get/1" do
    test "retrieves collected evidence by ID" do
      {:ok, evidence} = Manager.collect(build_collection_request())
      {:ok, retrieved} = Manager.get(evidence.id)

      assert retrieved.id == evidence.id
      assert retrieved.domain == evidence.domain
      assert retrieved.hash == evidence.hash
    end

    test "returns error for non-existent evidence" do
      assert {:error, :not_found} = Manager.get("ev_nonexistent")
    end
  end

  # ==========================================================================
  # query/1
  # ==========================================================================

  describe "query/1" do
    test "returns all evidence when no filters" do
      Manager.collect(build_collection_request())
      Manager.collect(build_collection_request(domain: "other.com"))

      {:ok, results} = Manager.query(%{})

      assert length(results) == 2
    end

    test "filters by domain" do
      Manager.collect(build_collection_request(domain: "example.com"))
      Manager.collect(build_collection_request(domain: "other.com"))

      {:ok, results} = Manager.query(%{domain: "example.com"})

      assert length(results) == 1
      assert hd(results).domain == "example.com"
    end

    test "filters by category" do
      Manager.collect(build_collection_request(category: :dns_discovery))
      Manager.collect(build_collection_request(category: :network_scan))

      {:ok, results} = Manager.query(%{category: :dns_discovery})

      assert length(results) == 1
      assert hd(results).category == :dns_discovery
    end

    test "filters by multiple categories" do
      Manager.collect(build_collection_request(category: :dns_discovery))
      Manager.collect(build_collection_request(category: :network_scan))
      Manager.collect(build_collection_request(category: :risk_assessment))

      {:ok, results} = Manager.query(%{category: [:dns_discovery, :network_scan]})

      assert length(results) == 2
    end

    test "filters by status" do
      Manager.collect(build_collection_request())

      {:ok, results} = Manager.query(%{status: :collected})

      assert length(results) == 1
      assert hd(results).status == :collected
    end

    test "returns empty list when no matches" do
      Manager.collect(build_collection_request(domain: "example.com"))

      {:ok, results} = Manager.query(%{domain: "nonexistent.com"})

      assert results == []
    end

    test "applies pagination with limit" do
      for _i <- 1..5 do
        Manager.collect(build_collection_request())
      end

      {:ok, results} = Manager.query(%{limit: 3})

      assert length(results) == 3
    end

    test "applies pagination with offset" do
      for _i <- 1..5 do
        Manager.collect(build_collection_request())
      end

      {:ok, results} = Manager.query(%{offset: 2, limit: 10})

      assert length(results) == 3
    end
  end

  # ==========================================================================
  # verify/1
  # ==========================================================================

  describe "verify/1" do
    test "verifies valid evidence" do
      {:ok, evidence} = Manager.collect(build_collection_request())
      {:ok, result} = Manager.verify(evidence.id)

      assert result.valid == true
      assert result.evidence_id == evidence.id
      assert result.hash_valid == true
      assert result.chain_valid == true
      assert result.issues == []
      assert %DateTime{} = result.verified_at
    end

    test "returns error for non-existent evidence" do
      assert {:error, :not_found} = Manager.verify("ev_nonexistent")
    end
  end

  # ==========================================================================
  # seal/2 and archive/2
  # ==========================================================================

  describe "seal/2" do
    test "seals collected evidence" do
      {:ok, evidence} = Manager.collect(build_collection_request())
      {:ok, sealed} = Manager.seal(evidence.id, "supervisor")

      assert sealed.status == :sealed
    end

    test "returns error for non-existent evidence" do
      assert {:error, :not_found} = Manager.seal("ev_nonexistent", "actor")
    end

    test "returns error for invalid status transition" do
      {:ok, evidence} = Manager.collect(build_collection_request())
      {:ok, _sealed} = Manager.seal(evidence.id, "supervisor")
      # Can't seal again
      assert {:error, {:invalid_transition, :sealed, :sealed}} =
               Manager.seal(evidence.id, "supervisor")
    end
  end

  describe "archive/2" do
    test "archives sealed evidence" do
      {:ok, evidence} = Manager.collect(build_collection_request())
      {:ok, _sealed} = Manager.seal(evidence.id, "supervisor")
      {:ok, archived} = Manager.archive(evidence.id, "archivist")

      assert archived.status == :archived
    end

    test "returns error for archiving collected evidence directly" do
      {:ok, evidence} = Manager.collect(build_collection_request())
      # Can't archive directly from collected
      assert {:error, {:invalid_transition, :collected, :archived}} =
               Manager.archive(evidence.id, "archivist")
    end
  end

  # ==========================================================================
  # export_package/2
  # ==========================================================================

  describe "export_package/2" do
    test "exports evidence package for domain" do
      Manager.collect(build_collection_request(domain: "export-test.com"))

      {:ok, package} = Manager.export_package("export-test.com")

      assert is_binary(package.package_id)
      assert String.starts_with?(package.package_id, "pkg_")
      assert package.domain == "export-test.com"
      assert length(package.evidence_items) == 1
      assert is_list(package.chain_of_custody)
      assert is_map(package.manifest)
      assert is_map(package.integrity)
      assert %DateTime{} = package.created_at
    end

    test "package manifest contains correct metadata" do
      Manager.collect(build_collection_request(domain: "manifest-test.com"))
      {:ok, package} = Manager.export_package("manifest-test.com")

      manifest = package.manifest
      assert manifest.version == "1.0.0"
      assert manifest.format == "prismatic-evidence-package"
      assert manifest.evidence_count == 1
      assert is_integer(manifest.total_size_bytes)
      assert is_list(manifest.categories)
      assert is_map(manifest.date_range)
    end

    test "package integrity contains hash and merkle root" do
      Manager.collect(build_collection_request(domain: "integrity-test.com"))
      {:ok, package} = Manager.export_package("integrity-test.com")

      integrity = package.integrity
      assert is_binary(integrity.package_hash)
      assert is_binary(integrity.merkle_root)
      assert integrity.algorithm == :sha256
    end

    test "returns error for domain with no evidence" do
      assert {:error, :no_evidence_for_domain} = Manager.export_package("empty.com")
    end
  end

  # ==========================================================================
  # stats/0
  # ==========================================================================

  describe "stats/0" do
    test "returns stats for empty manager" do
      {:ok, stats} = Manager.stats()

      assert stats.total_evidence == 0
      assert stats.domains == 0
      assert stats.by_category == %{}
      assert stats.by_status == %{}
    end

    test "tracks evidence counts" do
      Manager.collect(build_collection_request(domain: "a.com"))
      Manager.collect(build_collection_request(domain: "b.com"))

      {:ok, stats} = Manager.stats()

      assert stats.total_evidence == 2
      assert stats.domains == 2
    end

    test "tracks categories" do
      Manager.collect(build_collection_request(category: :dns_discovery))
      Manager.collect(build_collection_request(category: :network_scan))

      {:ok, stats} = Manager.stats()

      assert Map.get(stats.by_category, :dns_discovery) == 1
      assert Map.get(stats.by_category, :network_scan) == 1
    end
  end

  # ==========================================================================
  # health_check/0
  # ==========================================================================

  describe "health_check/0" do
    test "returns :ok" do
      assert Manager.health_check() == :ok
    end
  end

  # ==========================================================================
  # Helper Functions
  # ==========================================================================

  defp build_collection_request(overrides \\ []) do
    %{
      domain: Keyword.get(overrides, :domain, "example.com"),
      category: Keyword.get(overrides, :category, :dns_discovery),
      source: Keyword.get(overrides, :source, :security_trails),
      collector: Keyword.get(overrides, :collector, "system"),
      data: Keyword.get(overrides, :data, %{records: ["ns1.example.com", "ns2.example.com"]}),
      metadata: Keyword.get(overrides, :metadata, %{})
    }
  end
end
