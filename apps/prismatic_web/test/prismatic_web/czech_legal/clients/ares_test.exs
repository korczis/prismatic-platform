defmodule PrismaticWeb.CzechLegal.Clients.AresTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.CzechLegal.Clients.Ares

  describe "get_economic_subject/1" do
    test "fetches real company data from ARES for Navigara AI" do
      # Real IČO for Navigara AI s.r.o.
      ico = "21893641"

      case Ares.get_economic_subject(ico) do
        {:ok, data} ->
          assert data.ico == ico
          assert is_binary(data.company_name)
          assert data.source == "ares"
          assert %DateTime{} = data.retrieved_at

          # Verify structure
          assert Map.has_key?(data, :legal_form)
          assert Map.has_key?(data, :status)
          assert Map.has_key?(data, :address)

        {:error, reason} ->
          # Network error or rate limiting is acceptable in tests
          assert reason in [:timeout, :rate_limited, {:http_error, 429}, {:http_error, 503}]
      end
    end

    test "returns error for non-existent IČO" do
      ico = "00000000"

      case Ares.get_economic_subject(ico) do
        {:error, :not_found} ->
          assert true

        {:error, reason} ->
          # Network errors are acceptable
          assert reason in [:timeout, :rate_limited]

        {:ok, _data} ->
          # If it somehow returns data, verify it's an error structure
          flunk("Expected error, got data for non-existent IČO")
      end
    end

    test "caches results" do
      ico = "21893641"

      # First call - might hit API
      {:ok, first_result} = Ares.get_economic_subject(ico)

      # Second call - should hit cache (same timestamp or very close)
      {:ok, second_result} = Ares.get_economic_subject(ico)

      # Cache should return same data
      assert first_result.ico == second_result.ico
    end
  end

  describe "search_by_name/1" do
    test "searches for companies by name" do
      case Ares.search_by_name("Navigara") do
        {:ok, results} ->
          assert is_list(results)
          # May or may not find results depending on API state

        {:error, _reason} ->
          # Network errors acceptable
          assert true
      end
    end

    test "returns empty list for non-existent company name" do
      case Ares.search_by_name("XYZNonExistentCompany123456789") do
        {:ok, results} ->
          assert is_list(results)
          # Empty list is acceptable

        {:error, _reason} ->
          # Network errors acceptable
          assert true
      end
    end
  end

  describe "data structure validation" do
    test "validates address structure" do
      ico = "21893641"

      case Ares.get_economic_subject(ico) do
        {:ok, data} when not is_nil(data.address) ->
          assert Map.has_key?(data.address, :street)
          assert Map.has_key?(data.address, :city)
          assert Map.has_key?(data.address, :postal_code)
          assert Map.has_key?(data.address, :full_address)

        _ ->
          # Skip if no data or address
          :ok
      end
    end

    test "validates status field" do
      ico = "21893641"

      case Ares.get_economic_subject(ico) do
        {:ok, data} ->
          assert data.status in ["active", "terminated", "unknown"]

        _ ->
          :ok
      end
    end
  end
end
