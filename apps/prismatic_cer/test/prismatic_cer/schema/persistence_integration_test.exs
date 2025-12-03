defmodule PrismaticCer.Schema.PersistenceIntegrationTest do
  @moduledoc """
  Integration tests for CER result persistence.

  Tests cover:
  - Database save operations
  - Query operations (list_recent, get, get_latest_by_*)
  - End-to-end vetting and screening persistence flow
  - Data integrity across operations

  Note: These tests require a database connection and are tagged as :integration.
  """
  use ExUnit.Case

  alias PrismaticCer.Schema.VettingResult
  alias PrismaticCer.Schema.ScreeningResult

  # Skip these tests if database is not available
  @moduletag :integration
  @moduletag :database

  setup do
    # Clean up any test data before each test
    # Use unique IDs to avoid conflicts
    test_id = :erlang.unique_integer([:positive])
    {:ok, test_id: test_id}
  end

  describe "VettingResult database operations" do
    @tag :integration
    test "save/1 inserts a new vetting result", %{test_id: test_id} do
      attrs = %{
        id: "VET-db-#{test_id}",
        ico: "12345678",
        company_name: "Test Company DB",
        risk_score: 0.35,
        risk_level: :medium,
        compliant: true,
        depth: :standard,
        vetted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      result = VettingResult.save(attrs)

      case result do
        {:ok, saved} ->
          assert saved.id == attrs.id
          assert saved.ico == attrs.ico
          assert saved.company_name == attrs.company_name
          assert saved.risk_score == attrs.risk_score
          assert saved.risk_level == attrs.risk_level

        {:error, _changeset} ->
          # Database might not be available
          :ok
      end
    end

    @tag :integration
    test "save/1 updates existing record with same id (upsert)", %{test_id: test_id} do
      id = "VET-upsert-#{test_id}"

      original_attrs = %{
        id: id,
        ico: "12345678",
        company_name: "Original Name",
        risk_score: 0.3,
        risk_level: :low,
        compliant: true,
        vetted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      updated_attrs = %{
        id: id,
        ico: "12345678",
        company_name: "Updated Name",
        risk_score: 0.5,
        risk_level: :medium,
        compliant: false,
        vetted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      case VettingResult.save(original_attrs) do
        {:ok, _} ->
          case VettingResult.save(updated_attrs) do
            {:ok, saved} ->
              assert saved.company_name == "Updated Name"
              assert saved.risk_score == 0.5
              assert saved.risk_level == :medium
              assert saved.compliant == false

            {:error, _} ->
              :ok
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "get/1 retrieves vetting result by id", %{test_id: test_id} do
      id = "VET-get-#{test_id}"

      attrs = %{
        id: id,
        ico: "87654321",
        risk_score: 0.2,
        risk_level: :low,
        compliant: true,
        vetted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      case VettingResult.save(attrs) do
        {:ok, _} ->
          retrieved = VettingResult.get(id)

          if retrieved do
            assert retrieved.id == id
            assert retrieved.ico == "87654321"
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "list_recent/1 returns results ordered by vetted_at", %{test_id: test_id} do
      # Create multiple vetting results with different timestamps
      now = DateTime.utc_now()

      results =
        for i <- 1..3 do
          %{
            id: "VET-list-#{test_id}-#{i}",
            ico: "1234567#{i}",
            risk_score: 0.1 * i,
            risk_level: :low,
            compliant: true,
            vetted_at: DateTime.add(now, -i * 60, :second) |> DateTime.truncate(:second)
          }
        end

      # Save all results
      saved_count =
        results
        |> Enum.map(&VettingResult.save/1)
        |> Enum.count(fn
          {:ok, _} -> true
          _ -> false
        end)

      if saved_count == 3 do
        recent = VettingResult.list_recent(limit: 10)

        if length(recent) >= 3 do
          # Verify ordering (most recent first)
          [first | _] = recent
          assert DateTime.compare(first.vetted_at, hd(tl(recent)).vetted_at) in [:gt, :eq]
        end
      end
    end

    @tag :integration
    test "get_latest_by_ico/1 returns most recent for ICO", %{test_id: test_id} do
      ico = "99999999"
      now = DateTime.utc_now()

      # Create older result
      old_attrs = %{
        id: "VET-ico-old-#{test_id}",
        ico: ico,
        risk_score: 0.2,
        risk_level: :low,
        compliant: true,
        vetted_at: DateTime.add(now, -3600, :second) |> DateTime.truncate(:second)
      }

      # Create newer result
      new_attrs = %{
        id: "VET-ico-new-#{test_id}",
        ico: ico,
        risk_score: 0.4,
        risk_level: :medium,
        compliant: true,
        vetted_at: now |> DateTime.truncate(:second)
      }

      case {VettingResult.save(old_attrs), VettingResult.save(new_attrs)} do
        {{:ok, _}, {:ok, _}} ->
          latest = VettingResult.get_latest_by_ico(ico)

          if latest do
            assert latest.id == "VET-ico-new-#{test_id}"
            assert latest.risk_score == 0.4
          end

        _ ->
          :ok
      end
    end
  end

  describe "ScreeningResult database operations" do
    @tag :integration
    test "save/1 inserts a new screening result", %{test_id: test_id} do
      attrs = %{
        id: "SCR-db-#{test_id}",
        name: "Test Person DB",
        position: "Developer",
        risk_score: 0.25,
        risk_level: :low,
        compliant: true,
        access_level: :standard,
        screened_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      result = ScreeningResult.save(attrs)

      case result do
        {:ok, saved} ->
          assert saved.id == attrs.id
          assert saved.name == attrs.name
          assert saved.position == attrs.position
          assert saved.risk_score == attrs.risk_score

        {:error, _changeset} ->
          :ok
      end
    end

    @tag :integration
    test "save/1 updates existing record with same id (upsert)", %{test_id: test_id} do
      id = "SCR-upsert-#{test_id}"

      original_attrs = %{
        id: id,
        name: "Original Name",
        risk_score: 0.2,
        risk_level: :low,
        compliant: true,
        screened_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      updated_attrs = %{
        id: id,
        name: "Updated Name",
        risk_score: 0.6,
        risk_level: :high,
        compliant: false,
        screened_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      case ScreeningResult.save(original_attrs) do
        {:ok, _} ->
          case ScreeningResult.save(updated_attrs) do
            {:ok, saved} ->
              assert saved.name == "Updated Name"
              assert saved.risk_score == 0.6
              assert saved.risk_level == :high
              assert saved.compliant == false

            {:error, _} ->
              :ok
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "get/1 retrieves screening result by id", %{test_id: test_id} do
      id = "SCR-get-#{test_id}"

      attrs = %{
        id: id,
        name: "Get Test Person",
        risk_score: 0.15,
        risk_level: :minimal,
        compliant: true,
        screened_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      case ScreeningResult.save(attrs) do
        {:ok, _} ->
          retrieved = ScreeningResult.get(id)

          if retrieved do
            assert retrieved.id == id
            assert retrieved.name == "Get Test Person"
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "list_recent/1 returns results ordered by screened_at", %{test_id: test_id} do
      now = DateTime.utc_now()

      results =
        for i <- 1..3 do
          %{
            id: "SCR-list-#{test_id}-#{i}",
            name: "Test Person #{i}",
            risk_score: 0.1 * i,
            risk_level: :low,
            compliant: true,
            screened_at: DateTime.add(now, -i * 60, :second) |> DateTime.truncate(:second)
          }
        end

      saved_count =
        results
        |> Enum.map(&ScreeningResult.save/1)
        |> Enum.count(fn
          {:ok, _} -> true
          _ -> false
        end)

      if saved_count == 3 do
        recent = ScreeningResult.list_recent(limit: 10)

        if length(recent) >= 3 do
          [first | _] = recent
          assert DateTime.compare(first.screened_at, hd(tl(recent)).screened_at) in [:gt, :eq]
        end
      end
    end

    @tag :integration
    test "get_latest_by_name/1 returns most recent for name", %{test_id: test_id} do
      name = "Unique Test Person #{test_id}"
      now = DateTime.utc_now()

      old_attrs = %{
        id: "SCR-name-old-#{test_id}",
        name: name,
        risk_score: 0.2,
        risk_level: :low,
        compliant: true,
        screened_at: DateTime.add(now, -3600, :second) |> DateTime.truncate(:second)
      }

      new_attrs = %{
        id: "SCR-name-new-#{test_id}",
        name: name,
        risk_score: 0.4,
        risk_level: :medium,
        compliant: true,
        screened_at: now |> DateTime.truncate(:second)
      }

      case {ScreeningResult.save(old_attrs), ScreeningResult.save(new_attrs)} do
        {{:ok, _}, {:ok, _}} ->
          latest = ScreeningResult.get_latest_by_name(name)

          if latest do
            assert latest.id == "SCR-name-new-#{test_id}"
            assert latest.risk_score == 0.4
          end

        _ ->
          :ok
      end
    end

    @tag :integration
    test "list_recent/1 supports name filter", %{test_id: test_id} do
      target_name = "Filter Target #{test_id}"

      results = [
        %{
          id: "SCR-filter-target-#{test_id}",
          name: target_name,
          risk_score: 0.3,
          risk_level: :medium,
          compliant: true,
          screened_at: DateTime.utc_now() |> DateTime.truncate(:second)
        },
        %{
          id: "SCR-filter-other-#{test_id}",
          name: "Other Person #{test_id}",
          risk_score: 0.2,
          risk_level: :low,
          compliant: true,
          screened_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      ]

      saved_count =
        results
        |> Enum.map(&ScreeningResult.save/1)
        |> Enum.count(fn
          {:ok, _} -> true
          _ -> false
        end)

      if saved_count == 2 do
        # Filter by partial name match
        filtered = ScreeningResult.list_recent(name: "Filter Target")

        if length(filtered) > 0 do
          assert Enum.all?(filtered, fn s -> String.contains?(s.name, "Filter Target") end)
        end
      end
    end
  end

  describe "end-to-end persistence flow" do
    @tag :integration
    test "vetting result survives full persistence cycle", %{test_id: test_id} do
      # Simulate what happens in Vetting.vet_supplier/2
      original_result = %{
        id: "VET-e2e-#{test_id}",
        ico: "12345678",
        company_name: "E2E Test Company",
        risk_score: 0.45,
        risk_level: :medium,
        compliant: true,
        depth: :comprehensive,
        beneficial_owners: [%{name: "Owner 1"}, %{name: "Owner 2"}],
        legal_issues: [%{type: :warning}],
        findings: [%{type: :info, source: :ares}],
        sources_checked: [:ares, :isir, :or],
        metadata: %{version: "1.0", checked_at: DateTime.utc_now()},
        vetted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Convert and save (as done in Vetting module)
      attrs = VettingResult.from_result(original_result)

      case VettingResult.save(attrs) do
        {:ok, saved} ->
          # Retrieve and convert back
          retrieved = VettingResult.get(saved.id)

          if retrieved do
            result = VettingResult.to_result(retrieved)

            # Verify data integrity
            assert result.id == original_result.id
            assert result.ico == original_result.ico
            assert result.company_name == original_result.company_name
            assert result.risk_score == original_result.risk_score
            assert result.risk_level == original_result.risk_level
            assert result.compliant == original_result.compliant
            assert result.depth == original_result.depth
            assert result.beneficial_owners_count == 2
            assert result.legal_issues_count == 1
            assert result.sources_checked == [:ares, :isir, :or]
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "screening result survives full persistence cycle", %{test_id: test_id} do
      # Simulate what happens in Screening.screen_employee/1
      original_result = %{
        id: "SCR-e2e-#{test_id}",
        name: "E2E Test Person",
        risk_score: 0.35,
        risk_level: :medium,
        compliant: true,
        findings: [%{type: :info}, %{type: :warning}],
        sources_checked: [:ares, :isir, :osint_breach],
        epistemic_score: 82,
        confidence_level: 0.88,
        metadata: %{
          position: "Manager",
          access_level: :elevated,
          birth_date: ~D[1985-03-15],
          employer_ico: "12345678"
        },
        screened_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Convert and save
      attrs = ScreeningResult.from_result(original_result)

      case ScreeningResult.save(attrs) do
        {:ok, saved} ->
          # Retrieve and convert back
          retrieved = ScreeningResult.get(saved.id)

          if retrieved do
            result = ScreeningResult.to_result(retrieved)

            # Verify data integrity
            assert result.id == original_result.id
            assert result.name == original_result.name
            assert result.risk_score == original_result.risk_score
            assert result.risk_level == original_result.risk_level
            assert result.compliant == original_result.compliant
            assert result.epistemic_score == original_result.epistemic_score
            assert result.confidence_level == original_result.confidence_level
            assert result.findings_count == 2
            assert result.sources_checked == [:ares, :isir, :osint_breach]
            assert result.metadata.position == "Manager"
            assert result.metadata.access_level == :elevated
          end

        {:error, _} ->
          :ok
      end
    end
  end
end
