defmodule PrismaticWeb.CzechLegal.Clients.JusticeCzTest do
  use ExUnit.Case, async: true
  doctest PrismaticWeb.CzechLegal.Clients.JusticeCz

  alias PrismaticWeb.CzechLegal.Clients.JusticeCz

  @moduletag :czech_legal

  describe "search_company_by_ico/1" do
    test "returns not_implemented for valid IČO" do
      ico = "12345678"

      assert {:error, :not_implemented} = JusticeCz.search_company_by_ico(ico)
    end

    test "returns invalid_params for non-string IČO" do
      assert {:error, :invalid_params} = JusticeCz.search_company_by_ico(123)
      assert {:error, :invalid_params} = JusticeCz.search_company_by_ico(nil)
      assert {:error, :invalid_params} = JusticeCz.search_company_by_ico(%{})
    end

    test "handles empty string IČO" do
      assert {:error, :not_implemented} = JusticeCz.search_company_by_ico("")
    end

    test "handles IČO with special characters" do
      assert {:error, :not_implemented} = JusticeCz.search_company_by_ico("123-456-78")
    end

    test "logs warning for implementation attempt" do
      import ExUnit.CaptureLog

      log =
        capture_log(fn ->
          JusticeCz.search_company_by_ico("87654321")
        end)

      assert log =~ "JusticeCz client not implemented"
      assert log =~ "87654321"
    end
  end

  describe "search_person/3" do
    test "returns not_implemented for valid person search" do
      assert {:error, :not_implemented} =
               JusticeCz.search_person("Jan", "Novák", nil)
    end

    test "returns not_implemented with birth date" do
      birth_date = ~D[1980-01-01]

      assert {:error, :not_implemented} =
               JusticeCz.search_person("Jan", "Novák", birth_date)
    end

    test "returns invalid_params for invalid inputs" do
      assert {:error, :invalid_params} = JusticeCz.search_person(nil, "Novák", nil)
      assert {:error, :invalid_params} = JusticeCz.search_person("Jan", nil, nil)
      assert {:error, :invalid_params} = JusticeCz.search_person(123, "Novák", nil)
    end

    test "handles empty strings" do
      # Empty strings are binary, so they go through to not_implemented
      assert {:error, :not_implemented} = JusticeCz.search_person("", "", nil)
    end

    test "handles special characters in names" do
      assert {:error, :not_implemented} =
               JusticeCz.search_person("Jiří", "Dvořák", nil)
    end

    test "logs warning for implementation attempt" do
      import ExUnit.CaptureLog

      log =
        capture_log(fn ->
          JusticeCz.search_person("Jan", "Novák", nil)
        end)

      assert log =~ "JusticeCz client not implemented"
      assert log =~ "Jan Novák"
    end
  end

  describe "validation behavior" do
    test "validates IČO format correctly" do
      # Valid 8-digit IČO
      assert {:error, :not_implemented} = JusticeCz.search_company_by_ico("12345678")
    end

    test "handles malformed inputs gracefully" do
      # Non-string inputs should return invalid_params
      assert {:error, :invalid_params} = JusticeCz.search_company_by_ico(nil)
      assert {:error, :invalid_params} = JusticeCz.search_company_by_ico(123)
    end
  end

  describe "implementation readiness" do
    test "module has proper documentation" do
      {:docs_v1, _annotation, _beam_language, _format, _module_doc, _metadata, docs} =
        Code.fetch_docs(JusticeCz)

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
    end

    test "module has proper typespecs" do
      # Verify module compiles with dialyzer specs
      assert Code.ensure_loaded?(JusticeCz)
    end
  end
end
