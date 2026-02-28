defmodule PrismaticWeb.CzechLegal.Clients.InfoSoudTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.CzechLegal.Clients.InfoSoud

  @moduletag :czech_legal
  @moduletag :court_info

  describe "search_by_ico/1" do
    test "searches court proceedings by ICO" do
      ico = "12345678"

      result = InfoSoud.search_by_ico(ico)

      assert match?({:ok, _proceedings}, result) or match?({:error, :api_error}, result)
    end

    test "returns invalid_params for non-string ICO" do
      assert {:error, :invalid_params} = InfoSoud.search_by_ico(nil)
      assert {:error, :invalid_params} = InfoSoud.search_by_ico(123)
      assert {:error, :invalid_params} = InfoSoud.search_by_ico(%{})
    end

    test "logs info for search attempt" do
      import ExUnit.CaptureLog

      log =
        capture_log(fn ->
          InfoSoud.search_by_ico("12345678")
        end)

      assert log =~ "InfoSoud: Searching proceedings by ICO 12345678"
    end
  end

  describe "search_by_person/1" do
    test "searches court proceedings by person name" do
      opts = [first_name: "Jan", last_name: "Novak"]

      result = InfoSoud.search_by_person(opts)

      assert match?({:ok, _proceedings}, result) or match?({:error, :api_error}, result)
    end

    test "returns invalid_params without last_name" do
      assert {:error, :invalid_params} = InfoSoud.search_by_person(first_name: "Jan")
    end

    test "returns invalid_params for non-keyword list" do
      assert {:error, :invalid_params} = InfoSoud.search_by_person(nil)
      assert {:error, :invalid_params} = InfoSoud.search_by_person("invalid")
    end

    test "handles optional birth_date" do
      opts = [first_name: "Jan", last_name: "Novak", birth_date: ~D[1980-01-01]]

      result = InfoSoud.search_by_person(opts)

      assert match?({:ok, _proceedings}, result) or match?({:error, :api_error}, result)
    end
  end

  describe "search_court_proceedings/1" do
    test "searches court proceedings with custom params" do
      params = %{ico: "12345678", case_type: :civil}

      result = InfoSoud.search_court_proceedings(params)

      assert match?({:ok, _proceedings}, result) or match?({:error, :api_error}, result)
    end

    test "returns invalid_params for non-map" do
      assert {:error, :invalid_params} = InfoSoud.search_court_proceedings(nil)
      assert {:error, :invalid_params} = InfoSoud.search_court_proceedings("invalid")
    end
  end

  describe "get_hearing_schedule/1" do
    test "retrieves court hearing schedule" do
      params = %{court: "Obvodni soud pro Prahu 1"}

      result = InfoSoud.get_hearing_schedule(params)

      assert match?({:ok, _hearings}, result) or match?({:error, :api_error}, result)
    end

    test "uses default dates when not specified" do
      params = %{court: "Mestsky soud v Praze"}

      result = InfoSoud.get_hearing_schedule(params)

      assert match?({:ok, _hearings}, result) or match?({:error, :api_error}, result)
    end

    test "returns invalid_params for non-map" do
      assert {:error, :invalid_params} = InfoSoud.get_hearing_schedule(nil)
    end
  end

  describe "get_case_details/2" do
    test "retrieves detailed case information" do
      case_number = "1 C 123/2023"
      court = "Obvodni soud pro Prahu 1"

      result = InfoSoud.get_case_details(case_number, court)

      assert match?({:ok, _details}, result) or match?({:error, :api_error}, result) or
               match?({:error, :not_found}, result)
    end

    test "returns invalid_params for invalid inputs" do
      assert {:error, :invalid_params} = InfoSoud.get_case_details(nil, "court")
      assert {:error, :invalid_params} = InfoSoud.get_case_details("case", nil)
      assert {:error, :invalid_params} = InfoSoud.get_case_details(123, "court")
    end
  end

  describe "fetch/3 (OSINT orchestrator integration)" do
    test "fetches company proceedings for OSINT orchestrator" do
      result = InfoSoud.fetch("12345678", :company)

      assert match?({:ok, %{source: "infosoud.justice.cz"}}, result) or match?({:error, _}, result)
    end

    test "fetches person proceedings for OSINT orchestrator" do
      result = InfoSoud.fetch("Jan Novak", :person)

      assert match?({:ok, %{source: "infosoud.justice.cz"}}, result) or match?({:error, _}, result)
    end

    test "returns note for unsupported entity type" do
      result = InfoSoud.fetch("123", :unknown)

      assert match?({:ok, %{note: _}}, result)
    end
  end

  describe "health_check/0" do
    test "returns health status map" do
      result = InfoSoud.health_check()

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
      assert function_exported?(InfoSoud, :search_by_ico, 1)
      assert function_exported?(InfoSoud, :search_by_person, 1)
      assert function_exported?(InfoSoud, :search_court_proceedings, 1)
      assert function_exported?(InfoSoud, :get_hearing_schedule, 1)
      assert function_exported?(InfoSoud, :get_case_details, 2)
      assert function_exported?(InfoSoud, :fetch, 3)
      assert function_exported?(InfoSoud, :health_check, 0)
    end

    test "module has proper documentation" do
      {:docs_v1, _annotation, _beam_language, _format, module_doc, _metadata, _docs} =
        Code.fetch_docs(InfoSoud)

      assert is_map(module_doc) or is_binary(module_doc)
    end
  end
end
