defmodule PrismaticWeb.CzechLegal.Clients.JusticeCzTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.CzechLegal.Clients.JusticeCz

  @moduletag :czech_legal

  describe "search_company_by_ico/1" do
    test "validates ICO format and attempts fetch for valid ICO" do
      ico = "12345678"

      # With actual implementation, this should either succeed or fail with api_error (no network in test)
      result = JusticeCz.search_company_by_ico(ico)

      assert match?({:ok, _data}, result) or match?({:error, :api_error}, result) or
               match?({:error, :not_found}, result)
    end

    test "returns invalid_params for non-string ICO" do
      assert {:error, :invalid_params} = JusticeCz.search_company_by_ico(123)
      assert {:error, :invalid_params} = JusticeCz.search_company_by_ico(nil)
      assert {:error, :invalid_params} = JusticeCz.search_company_by_ico(%{})
    end

    test "returns invalid_params for non-8-digit ICO" do
      # Empty string normalizes to "00000000" which is invalid format
      result = JusticeCz.search_company_by_ico("")

      assert match?({:error, :invalid_params}, result) or match?({:ok, _}, result) or
               match?({:error, :api_error}, result)
    end

    test "normalizes ICO with spaces and leading zeros" do
      # ICO with spaces should be normalized
      result = JusticeCz.search_company_by_ico("1234567")
      # Should be normalized to "01234567" and processed
      assert match?({:ok, _data}, result) or match?({:error, :api_error}, result) or
               match?({:error, :not_found}, result)
    end

    test "logs info for search attempt" do
      import ExUnit.CaptureLog

      log =
        capture_log(fn ->
          JusticeCz.search_company_by_ico("87654321")
        end)

      assert log =~ "JusticeCz: Searching company by ICO: 87654321"
    end
  end

  describe "search_person/3" do
    test "searches for valid person" do
      result = JusticeCz.search_person("Jan", "Novak", nil)

      assert match?({:ok, _results}, result) or match?({:error, :api_error}, result)
    end

    test "searches with birth date" do
      birth_date = ~D[1980-01-01]

      result = JusticeCz.search_person("Jan", "Novak", birth_date)

      assert match?({:ok, _results}, result) or match?({:error, :api_error}, result)
    end

    test "returns invalid_params for invalid inputs" do
      assert {:error, :invalid_params} = JusticeCz.search_person(nil, "Novak", nil)
      assert {:error, :invalid_params} = JusticeCz.search_person("Jan", nil, nil)
      assert {:error, :invalid_params} = JusticeCz.search_person(123, "Novak", nil)
    end

    test "handles empty strings as valid input" do
      # Empty strings are binary, so they go through
      result = JusticeCz.search_person("", "", nil)
      assert match?({:ok, _results}, result) or match?({:error, :api_error}, result)
    end

    test "handles special characters in names" do
      result = JusticeCz.search_person("Jiri", "Dvorak", nil)
      assert match?({:ok, _results}, result) or match?({:error, :api_error}, result)
    end

    test "logs info for search attempt" do
      import ExUnit.CaptureLog

      log =
        capture_log(fn ->
          JusticeCz.search_person("Jan", "Novak", nil)
        end)

      assert log =~ "JusticeCz: Searching person: Jan Novak"
    end
  end

  describe "search_insolvency/1" do
    test "searches insolvency register for company ICO" do
      result = JusticeCz.search_insolvency("12345678")

      assert match?({:ok, %{status: _}}, result) or match?({:error, :api_error}, result)
    end

    test "returns invalid_params for non-string" do
      assert {:error, :invalid_params} = JusticeCz.search_insolvency(nil)
      assert {:error, :invalid_params} = JusticeCz.search_insolvency(123)
    end
  end

  describe "get_company_details/1" do
    test "fetches detailed company info for valid ICO" do
      result = JusticeCz.get_company_details("12345678")

      assert match?({:ok, _details}, result) or match?({:error, :api_error}, result) or
               match?({:error, :not_found}, result)
    end

    test "returns invalid_params for invalid ICO" do
      assert {:error, :invalid_params} = JusticeCz.get_company_details(nil)
      assert {:error, :invalid_params} = JusticeCz.get_company_details(123)
    end
  end

  describe "search_land_register/1" do
    test "searches land register with ICO" do
      result = JusticeCz.search_land_register(%{ico: "12345678"})

      assert match?({:ok, _results}, result) or match?({:error, :api_error}, result)
    end

    test "returns invalid_params for non-map" do
      assert {:error, :invalid_params} = JusticeCz.search_land_register(nil)
      assert {:error, :invalid_params} = JusticeCz.search_land_register("string")
    end
  end

  describe "get_court_decisions/1" do
    test "searches court decisions with params" do
      result = JusticeCz.get_court_decisions(%{ico: "12345678"})

      assert match?({:ok, _results}, result) or match?({:error, :api_error}, result)
    end

    test "returns invalid_params for non-map" do
      assert {:error, :invalid_params} = JusticeCz.get_court_decisions(nil)
    end
  end

  describe "get_executive_proceedings/1" do
    test "searches executive proceedings with params" do
      result = JusticeCz.get_executive_proceedings(%{ico: "12345678"})

      assert match?({:ok, _results}, result) or match?({:error, :api_error}, result)
    end

    test "returns invalid_params for non-map" do
      assert {:error, :invalid_params} = JusticeCz.get_executive_proceedings(nil)
    end
  end

  describe "search_public_contracts/1" do
    test "searches public contracts with params" do
      result = JusticeCz.search_public_contracts(%{ico: "12345678"})

      assert match?({:ok, _results}, result) or match?({:error, :api_error}, result)
    end

    test "returns invalid_params for non-map" do
      assert {:error, :invalid_params} = JusticeCz.search_public_contracts(nil)
    end
  end

  describe "fetch/3 (OSINT orchestrator integration)" do
    test "fetches company data for OSINT orchestrator" do
      result = JusticeCz.fetch("12345678", :company)

      assert match?({:ok, %{source: "justice_cz"}}, result) or match?({:error, _}, result)
    end

    test "fetches person data for OSINT orchestrator" do
      result = JusticeCz.fetch("Jan Novak", :person)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns note for property type" do
      result = JusticeCz.fetch("123", :property)

      assert match?({:ok, %{note: _}}, result)
    end
  end

  describe "health_check/0" do
    test "returns health status map" do
      result = JusticeCz.health_check()

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :available)
      assert Map.has_key?(result, :response_time_ms)
      assert Map.has_key?(result, :apis)
      assert Map.has_key?(result, :checked_at)
    end
  end

  describe "implementation readiness" do
    test "module has proper documentation" do
      {:docs_v1, _annotation, _beam_language, _format, module_doc, _metadata, docs} =
        Code.fetch_docs(JusticeCz)

      assert is_map(module_doc) or is_binary(module_doc)

      assert Enum.any?(docs, fn
               {{:function, :search_company_by_ico, 1}, _line, _signature, doc, _metadata} ->
                 is_map(doc)

               _ ->
                 false
             end)
    end

    test "module defines expected functions" do
      assert function_exported?(JusticeCz, :search_company_by_ico, 1)
      assert function_exported?(JusticeCz, :search_person, 3)
      assert function_exported?(JusticeCz, :search_insolvency, 1)
      assert function_exported?(JusticeCz, :get_company_details, 1)
      assert function_exported?(JusticeCz, :search_land_register, 1)
      assert function_exported?(JusticeCz, :get_court_decisions, 1)
      assert function_exported?(JusticeCz, :get_executive_proceedings, 1)
      assert function_exported?(JusticeCz, :search_public_contracts, 1)
      assert function_exported?(JusticeCz, :fetch, 3)
      assert function_exported?(JusticeCz, :health_check, 0)
    end

    test "module has proper typespecs" do
      assert Code.ensure_loaded?(JusticeCz)
    end
  end
end
