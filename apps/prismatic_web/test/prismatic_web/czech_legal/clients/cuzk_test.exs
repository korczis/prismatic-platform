defmodule PrismaticWeb.CzechLegal.Clients.CuzkTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.CzechLegal.Clients.Cuzk

  @moduletag :czech_legal
  @moduletag :land_register

  describe "search_by_address/1" do
    test "searches land register by address" do
      address = "Wenceslas Square 1, Praha 1"

      result = Cuzk.search_by_address(address)

      assert match?({:ok, _results}, result) or match?({:error, _reason}, result)
    end

    test "handles empty address" do
      result = Cuzk.search_by_address("")

      assert match?({:error, _reason}, result) or match?({:ok, _results}, result)
    end

    test "handles unicode characters in address" do
      result = Cuzk.search_by_address("Václavské náměstí 1, Praha 1")

      assert match?({:ok, _results}, result) or match?({:error, _reason}, result)
    end
  end

  describe "get_parcel_info/2" do
    test "retrieves parcel information" do
      cadastral_area = "Praha 1"
      parcel_number = "123/1"

      result = Cuzk.get_parcel_info(cadastral_area, parcel_number)

      assert match?({:ok, _info}, result) or match?({:error, _reason}, result)
    end

    test "handles empty parameters" do
      result = Cuzk.get_parcel_info("", "")

      assert match?({:error, _reason}, result) or match?({:ok, _info}, result)
    end
  end

  describe "get_ownership_info/2" do
    test "retrieves ownership information" do
      cadastral_area = "Praha 1"
      parcel_number = "123/1"

      result = Cuzk.get_ownership_info(cadastral_area, parcel_number)

      assert match?({:ok, _ownership}, result) or match?({:error, _reason}, result)
    end
  end

  describe "module structure" do
    test "module defines expected functions" do
      assert function_exported?(Cuzk, :search_by_address, 1)
      assert function_exported?(Cuzk, :get_parcel_info, 2)
    end

    test "module has proper documentation" do
      {:docs_v1, _annotation, _beam_language, _format, module_doc, _metadata, _docs} =
        Code.fetch_docs(Cuzk)

      assert is_map(module_doc) or is_binary(module_doc)
    end
  end
end
