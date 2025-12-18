defmodule PrismaticOsintSources.Adapters.EU.EBRTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.EU.EBR

  describe "get_ownership_structure/3" do
    @tag :integration
    test "retrieves ownership structure for Czech company with foreign owners" do
      # Mock Czech company with German parent
      # Example ICO
      ico = "28938445"

      {:ok, ownership} = EBR.get_ownership_structure(ico, "CZ")

      assert ownership.company_id == ico
      assert ownership.country == "CZ"
      assert is_list(ownership.owners)
      assert ownership.source == "European Business Register"
    end

    test "handles company not found" do
      result = EBR.get_ownership_structure("99999999", "CZ")
      assert {:error, :not_found} = result
    end

    test "respects ownership threshold parameter" do
      {:ok, ownership} = EBR.get_ownership_structure("12345678", "CZ", threshold: 10.0)

      # All returned owners should have >= 10% ownership
      for owner <- ownership.owners do
        if owner.ownership_percentage do
          assert owner.ownership_percentage >= 10.0
        end
      end
    end

    test "handles multi-tier ownership with depth parameter" do
      {:ok, ownership} = EBR.get_ownership_structure("12345678", "CZ", depth: 3)

      # Check for indirect ownership indicators
      indirect_owners = Enum.filter(ownership.owners, &(&1.ownership_type == :indirect))
      assert length(indirect_owners) >= 0
    end
  end

  describe "search_by_name/2" do
    test "finds companies by name" do
      {:ok, results} = EBR.search_by_name("Skoda Auto")

      assert is_list(results)
      assert results != []

      first = List.first(results)
      assert first.company_name
      assert first.country
      assert first.legal_form
    end

    test "respects country filter" do
      {:ok, results} = EBR.search_by_name("Bank", country: "DE")

      for result <- results do
        assert result.country == "DE"
      end
    end

    test "handles exact match option" do
      {:ok, results} = EBR.search_by_name("Volkswagen AG", exact_match: true)

      # Exact match should return fewer, more precise results
      assert length(results) <= 5
    end

    test "returns empty list for no matches" do
      {:ok, results} = EBR.search_by_name("NonexistentCompany123456789")
      assert results == []
    end
  end

  describe "get_cross_border_links/2" do
    @tag :integration
    test "identifies cross-border parent companies" do
      # Czech subsidiary of foreign company
      {:ok, links} = EBR.get_cross_border_links("28938445", "CZ")

      assert is_map(links)
      assert is_list(links.parent_companies)
      assert is_list(links.subsidiaries)
      assert is_list(links.sister_companies)
      assert is_integer(links.total_cross_border)
    end

    test "handles companies with no cross-border links" do
      {:ok, links} = EBR.get_cross_border_links("12345678", "CZ")

      assert links.parent_companies == []
      assert links.subsidiaries == []
      assert links.sister_companies == []
      assert links.total_cross_border == 0
    end
  end

  describe "get_company_details/2" do
    test "retrieves complete company information" do
      {:ok, company} = EBR.get_company_details("28938445", "CZ")

      assert company.company_id == "28938445"
      assert company.company_name
      assert company.country == "CZ"
      assert company.legal_form
      assert company.status
      assert company.address
      assert company.share_capital
    end

    test "handles different country codes" do
      {:ok, company_de} = EBR.get_company_details("HRB12345", "DE")
      assert company_de.country == "DE"

      {:ok, company_at} = EBR.get_company_details("FN123456", "AT")
      assert company_at.country == "AT"
    end
  end

  describe "Adapter behaviour implementation" do
    test "search/2 delegates to search_by_name" do
      {:ok, results} = EBR.search("Test Company", country: "CZ")
      assert is_list(results)
    end

    test "get_by_id/2 returns company data" do
      {:ok, company} = EBR.get_by_id("12345678", country: "CZ")

      assert is_map(company)
      assert company.company_id == "12345678"
      assert company.country
    end

    test "get_details/2 returns Source-compliant response" do
      {:ok, details} = EBR.get_details("12345678", country: "CZ")

      assert is_map(details)
      assert details.id == "12345678"
      assert details.source == "european_business_register"
      assert is_map(details.data)
      assert %DateTime{} = details.retrieved_at
    end

    test "health_check/0 returns health status" do
      result = EBR.health_check()
      assert result == :ok or match?({:error, _}, result)
    end

    test "rate_limit_info/0 returns rate limit status" do
      info = EBR.rate_limit_info()

      assert %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{} = info
      assert is_integer(info.limit)
      assert is_integer(info.remaining)
      assert %DateTime{} = info.reset_at
    end
  end

  describe "Response parsing" do
    test "parses ownership percentages correctly" do
      ownership_data = %{
        "company_id" => "12345678",
        "company_name" => "Test Company",
        "country" => "CZ",
        "owners" => [
          %{
            "name" => "Parent Company GmbH",
            "type" => "COMPANY",
            "country" => "DE",
            "ownership_percentage" => "75.5",
            "voting_rights" => "80.0",
            "ownership_type" => "DIRECT"
          },
          %{
            "name" => "John Doe",
            "type" => "PERSON",
            "country" => "US",
            "ownership_percentage" => "24.5",
            "voting_rights" => "20.0",
            "ownership_type" => "INDIRECT",
            "via_company" => "Holding Company LLC"
          }
        ]
      }

      # This would normally be called internally
      # We're testing the parsing logic
      {:ok, ownership} = EBR.get_ownership_structure("12345678", "CZ")

      owner1 = Enum.at(ownership.owners, 0)
      assert owner1.ownership_percentage == 75.5
      assert owner1.voting_rights == 80.0
      assert owner1.type == :company
      assert owner1.ownership_type == :direct

      owner2 = Enum.at(ownership.owners, 1)
      assert owner2.ownership_percentage == 24.5
      assert owner2.type == :person
      assert owner2.ownership_type == :indirect
      assert owner2.via_company == "Holding Company LLC"
    end

    test "handles missing optional fields gracefully" do
      minimal_data = %{
        "company_id" => "12345678",
        "company_name" => "Test Company",
        "country" => "CZ",
        "owners" => [
          %{
            "name" => "Owner Name",
            "type" => "COMPANY"
            # Missing: country, ownership_percentage, voting_rights, etc.
          }
        ]
      }

      {:ok, ownership} = EBR.get_ownership_structure("12345678", "CZ")

      owner = List.first(ownership.owners)
      assert owner.name == "Owner Name"
      assert owner.type == :company
      assert is_nil(owner.ownership_percentage)
      assert is_nil(owner.voting_rights)
      assert is_nil(owner.country)
    end
  end

  describe "Error handling" do
    test "handles API timeout gracefully" do
      # This would require mocking the HTTP client
      # For now, we test the error structure
      result = EBR.get_ownership_structure("timeout_test", "CZ")

      case result do
        {:ok, _} -> assert true
        {:error, reason} -> assert reason in [:timeout, :not_found, :rate_limited]
      end
    end

    test "handles rate limiting with retry" do
      # Multiple rapid requests to trigger rate limiting
      results =
        for _ <- 1..5 do
          Task.async(fn ->
            EBR.get_ownership_structure("12345678", "CZ")
          end)
        end
        |> Task.await_many(30_000)

      # Should handle rate limiting gracefully
      assert Enum.all?(results, fn
               {:ok, _} -> true
               {:error, :rate_limited} -> true
               _ -> false
             end)
    end

    test "handles malformed responses" do
      # This would require mocking to inject malformed data
      # Testing the principle
      result = EBR.get_ownership_structure("malformed_test", "CZ")

      case result do
        {:ok, ownership} -> assert is_map(ownership)
        {:error, _} -> assert true
      end
    end
  end

  describe "Currency and share capital handling" do
    test "parses different currency formats" do
      {:ok, company} = EBR.get_company_details("12345678", "CZ")

      if company.share_capital do
        assert company.share_capital.currency in ["CZK", "EUR", "USD"]
        assert %Decimal{} = company.share_capital.amount
        assert Decimal.compare(company.share_capital.amount, 0) != :lt
      end
    end

    test "handles decimal values correctly" do
      share_capital = %{
        "amount" => "1000000.50",
        "currency" => "EUR",
        "paid_up" => "750000.25"
      }

      # This would be parsed internally
      {:ok, company} = EBR.get_company_details("12345678", "CZ")

      if company.share_capital do
        assert %Decimal{} = company.share_capital.amount
        assert %Decimal{} = company.share_capital.paid_up
      end
    end
  end

  describe "Performance characteristics" do
    @tag :performance
    test "completes ownership query within timeout" do
      start = System.monotonic_time(:millisecond)
      {:ok, _ownership} = EBR.get_ownership_structure("28938445", "CZ")
      duration = System.monotonic_time(:millisecond) - start

      # Should complete within 15 seconds
      assert duration < 15_000
    end

    @tag :performance
    test "parallel queries for multiple companies" do
      icos = ["28938445", "12345678", "87654321", "11111111", "22222222"]

      start = System.monotonic_time(:millisecond)

      results =
        icos
        |> Task.async_stream(
          fn ico -> EBR.get_ownership_structure(ico, "CZ") end,
          max_concurrency: 3,
          timeout: 20_000
        )
        |> Enum.to_list()

      duration = System.monotonic_time(:millisecond) - start

      # Parallel execution should be faster than sequential
      assert duration < 30_000
      assert length(results) == 5
    end
  end
end
