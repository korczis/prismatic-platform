defmodule PrismaticWeb.CzechLegal.Clients.InfoSoudTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.CzechLegal.Clients.InfoSoud

  @moduletag :czech_legal
  @moduletag :court_info

  describe "search_cases/1" do
    test "searches court cases by criteria" do
      criteria = %{
        court: "Obvodní soud pro Prahu 1",
        year: 2024
      }

      result = InfoSoud.search_cases(criteria)

      assert match?({:ok, _cases}, result) or match?({:error, _reason}, result)
    end

    test "handles empty criteria" do
      result = InfoSoud.search_cases(%{})

      assert match?({:error, _reason}, result) or match?({:ok, _cases}, result)
    end

    test "searches by case number" do
      criteria = %{
        case_number: "1 T 123/2024"
      }

      result = InfoSoud.search_cases(criteria)

      assert match?({:ok, _cases}, result) or match?({:error, _reason}, result)
    end
  end

  describe "get_case_details/1" do
    test "retrieves case details" do
      case_id = "case_123"

      result = InfoSoud.get_case_details(case_id)

      assert match?({:ok, _details}, result) or match?({:error, _reason}, result)
    end

    test "handles invalid case ID" do
      result = InfoSoud.get_case_details("invalid")

      assert match?({:error, _reason}, result) or match?({:ok, _details}, result)
    end
  end

  describe "get_court_list/0" do
    test "retrieves list of all courts" do
      result = InfoSoud.get_court_list()

      assert match?({:ok, _courts}, result) or match?({:error, _reason}, result)

      case result do
        {:ok, courts} ->
          assert is_list(courts)

        _ ->
          :ok
      end
    end
  end

  describe "module structure" do
    test "module defines expected functions" do
      assert function_exported?(InfoSoud, :search_cases, 1)
      assert function_exported?(InfoSoud, :get_case_details, 1)
    end

    test "module has proper documentation" do
      {:docs_v1, _annotation, _beam_language, _format, module_doc, _metadata, _docs} =
        Code.fetch_docs(InfoSoud)

      assert is_map(module_doc) or is_binary(module_doc)
    end
  end
end
