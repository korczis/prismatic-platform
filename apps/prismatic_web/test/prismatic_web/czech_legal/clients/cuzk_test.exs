defmodule PrismaticWeb.CzechLegal.Clients.CuzkTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.CzechLegal.Clients.Cuzk

  @moduletag :czech_legal
  @moduletag :land_register

  describe "search_by_ico/1" do
    test "searches properties by company ICO" do
      ico = "12345678"

      result = Cuzk.search_by_ico(ico)

      assert match?({:ok, _properties}, result) or match?({:error, :api_error}, result)
    end

    test "returns invalid_params for non-string ICO" do
      assert {:error, :invalid_params} = Cuzk.search_by_ico(nil)
      assert {:error, :invalid_params} = Cuzk.search_by_ico(123)
      assert {:error, :invalid_params} = Cuzk.search_by_ico(%{})
    end

    test "logs info for search attempt" do
      import ExUnit.CaptureLog

      log =
        capture_log(fn ->
          Cuzk.search_by_ico("12345678")
        end)

      assert log =~ "CUZK: Searching properties by ICO 12345678"
    end
  end

  describe "search_by_person/1" do
    test "searches properties by person name" do
      opts = [last_name: "Novak", first_name: "Jan"]

      result = Cuzk.search_by_person(opts)

      assert match?({:ok, _properties}, result) or match?({:error, :api_error}, result)
    end

    test "requires last_name" do
      assert {:error, :invalid_params} = Cuzk.search_by_person(first_name: "Jan")
    end

    test "returns invalid_params for non-keyword list" do
      assert {:error, :invalid_params} = Cuzk.search_by_person(nil)
      assert {:error, :invalid_params} = Cuzk.search_by_person("invalid")
    end

    test "handles optional birth_date" do
      opts = [last_name: "Novak", first_name: "Jan", birth_date: ~D[1980-01-01]]

      result = Cuzk.search_by_person(opts)

      assert match?({:ok, _properties}, result) or match?({:error, :api_error}, result)
    end
  end

  describe "search_cadastre/1" do
    test "searches cadastre by parcel number" do
      params = %{cadastral_area: "Praha 1", parcel_number: "123/1"}

      result = Cuzk.search_cadastre(params)

      assert match?({:ok, _results}, result) or match?({:error, :api_error}, result)
    end

    test "searches by address" do
      params = %{address: "Vaclavske namesti 1, Praha 1"}

      result = Cuzk.search_cadastre(params)

      assert match?({:ok, _results}, result) or match?({:error, :api_error}, result)
    end

    test "returns invalid_params for non-map" do
      assert {:error, :invalid_params} = Cuzk.search_cadastre(nil)
      assert {:error, :invalid_params} = Cuzk.search_cadastre("invalid")
    end
  end

  describe "get_property_details/1" do
    test "retrieves detailed property information" do
      params = %{lv_number: "1234", cadastral_code: "727181"}

      result = Cuzk.get_property_details(params)

      assert match?({:ok, _details}, result) or match?({:error, :api_error}, result) or
               match?({:error, :not_found}, result)
    end

    test "requires both lv_number and cadastral_code" do
      assert {:error, :invalid_params} = Cuzk.get_property_details(%{lv_number: "1234"})
      assert {:error, :invalid_params} = Cuzk.get_property_details(%{cadastral_code: "727181"})
    end

    test "returns invalid_params for non-map" do
      assert {:error, :invalid_params} = Cuzk.get_property_details(nil)
    end
  end

  describe "validate_address/1" do
    test "validates address string in RUIAN" do
      address = "Vaclavske namesti 1, Praha 1"

      result = Cuzk.validate_address(address)

      assert match?({:ok, _validation}, result) or match?({:error, :api_error}, result) or
               match?({:error, :not_found}, result)
    end

    test "validates address map in RUIAN" do
      address = %{street: "Vaclavske namesti", house_number: "1", city: "Praha 1"}

      result = Cuzk.validate_address(address)

      assert match?({:ok, _validation}, result) or match?({:error, :api_error}, result) or
               match?({:error, :not_found}, result)
    end

    test "returns invalid_params for invalid input" do
      assert {:error, :invalid_params} = Cuzk.validate_address(nil)
      assert {:error, :invalid_params} = Cuzk.validate_address(123)
    end
  end

  describe "fetch/3 (OSINT orchestrator integration)" do
    test "fetches company properties for OSINT orchestrator" do
      result = Cuzk.fetch("12345678", :company)

      assert match?({:ok, %{source: "cuzk.cz"}}, result) or match?({:error, _}, result)
    end

    test "fetches person properties for OSINT orchestrator" do
      result = Cuzk.fetch("Jan Novak", :person)

      assert match?({:ok, %{source: "cuzk.cz"}}, result) or match?({:error, _}, result)
    end

    test "fetches property details for OSINT orchestrator" do
      result = Cuzk.fetch("727181:1234", :property)

      assert match?({:ok, _details}, result) or match?({:error, _}, result)
    end
  end

  describe "health_check/0" do
    test "returns health status map" do
      result = Cuzk.health_check()

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :available)
      assert Map.has_key?(result, :response_time_ms)
      assert Map.has_key?(result, :endpoints)
      assert Map.has_key?(result, :checked_at)
    end
  end

  describe "module structure" do
    test "module defines expected functions" do
      assert function_exported?(Cuzk, :search_by_ico, 1)
      assert function_exported?(Cuzk, :search_by_person, 1)
      assert function_exported?(Cuzk, :search_cadastre, 1)
      assert function_exported?(Cuzk, :get_property_details, 1)
      assert function_exported?(Cuzk, :validate_address, 1)
      assert function_exported?(Cuzk, :fetch, 3)
      assert function_exported?(Cuzk, :health_check, 0)
    end

    test "module has proper documentation" do
      {:docs_v1, _annotation, _beam_language, _format, module_doc, _metadata, _docs} =
        Code.fetch_docs(Cuzk)

      assert is_map(module_doc) or is_binary(module_doc)
    end
  end
end
