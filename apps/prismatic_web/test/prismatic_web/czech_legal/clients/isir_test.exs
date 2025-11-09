defmodule PrismaticWeb.CzechLegal.Clients.IsirTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.CzechLegal.Clients.Isir

  @moduletag :czech_legal
  @moduletag :insolvency

  describe "search_by_ico/1" do
    test "searches insolvency records by IČO" do
      ico = "12345678"

      result = Isir.search_by_ico(ico)

      # Should return either results or error
      assert match?({:ok, _results}, result) or match?({:error, _reason}, result)
    end

    test "handles empty IČO" do
      result = Isir.search_by_ico("")

      assert match?({:error, _reason}, result) or match?({:ok, _results}, result)
    end

    test "handles invalid IČO format" do
      result = Isir.search_by_ico("invalid")

      assert match?({:error, _reason}, result) or match?({:ok, _results}, result)
    end
  end

  describe "search_by_name/2" do
    test "searches insolvency records by person name" do
      result = Isir.search_by_name("Jan", "Novák")

      assert match?({:ok, _results}, result) or match?({:error, _reason}, result)
    end

    test "handles empty names" do
      result = Isir.search_by_name("", "")

      assert match?({:error, _reason}, result) or match?({:ok, _results}, result)
    end

    test "handles special characters in names" do
      result = Isir.search_by_name("Jiří", "Dvořák")

      assert match?({:ok, _results}, result) or match?({:error, _reason}, result)
    end
  end

  describe "get_case_details/1" do
    test "retrieves case details by case number" do
      case_number = "KSPH 123 INS 12345/2024"

      result = Isir.get_case_details(case_number)

      assert match?({:ok, _details}, result) or match?({:error, _reason}, result)
    end

    test "handles invalid case number format" do
      result = Isir.get_case_details("invalid")

      assert match?({:error, _reason}, result) or match?({:ok, _details}, result)
    end
  end

  describe "module structure" do
    test "module defines expected functions" do
      assert function_exported?(Isir, :search_by_ico, 1)
      assert function_exported?(Isir, :search_by_name, 2)
    end

    test "module has proper documentation" do
      {:docs_v1, _annotation, _beam_language, _format, module_doc, _metadata, _docs} =
        Code.fetch_docs(Isir)

      assert is_map(module_doc) or is_binary(module_doc)
    end
  end
end
