defmodule Prismatic.DataSources.Connectors.CzechAresTest do
  @moduledoc """
  Regression tests for GitLab #2104: the `czech_ares` connector read `pravniForma` as a
  `{kod, nazev}` map (`legal_form["kod"]` raises on the code string every ARES v3 record
  carries) and economic activities from `cinnosti`, which the record does not have.

  Runs the captured ARES v3 records (`test/fixtures/ares/`) through
  `CzechAres.parse_company_data/2`, wrapped in the search envelope the connector reads.
  """
  use ExUnit.Case, async: true

  alias Prismatic.DataSources.Connectors.CzechAres

  @fixtures Path.expand("../../../fixtures/ares", __DIR__)

  defp envelope(ico) do
    record =
      @fixtures |> Path.join("ekonomicke_subjekty_#{ico}.json") |> File.read!() |> Jason.decode!()

    %{"pocetCelkem" => 1, "ekonomickeSubjekty" => [record]}
  end

  test "positive control: the captured record carries pravniForma as a code string" do
    assert %{"ekonomickeSubjekty" => [%{"pravniForma" => "121"}]} = envelope("00177041")
  end

  test "the legal form is the code with its name from the code list" do
    assert {:ok, data} = CzechAres.parse_company_data(envelope("00177041"), %{})

    assert data.legal_form == %{code: "121", text: "Akciová společnost"}
    assert data.business_name == "Škoda Auto a.s."
  end

  test "economic activities are the CZ-NACE codes, without invented names" do
    config = %{"include_economic_activities" => true}

    assert {:ok, data} = CzechAres.parse_company_data(envelope("25083325"), config)

    assert data.economic_activities == [%{code: "64190", text: nil, primary: nil}]
  end

  test "a record without czNace has unknown activities, not an empty list" do
    %{"ekonomickeSubjekty" => [record]} = envelope("25083325")
    body = %{"ekonomickeSubjekty" => [Map.delete(record, "czNace")]}

    assert {:ok, data} =
             CzechAres.parse_company_data(body, %{"include_economic_activities" => true})

    assert data.economic_activities == nil
  end

  test "an empty search answer is no result" do
    assert CzechAres.parse_company_data(%{"ekonomickeSubjekty" => []}, %{}) ==
             {:error, :no_results_found}
  end

  # The connector used to GET /vyhledat (the endpoint takes POST only) and parse a base
  # record as a search envelope.
  describe "request_spec/1" do
    test "an IČO is one base record by GET; a name is a POST search" do
      assert {:ok, {:get, url, nil}} = CzechAres.request_spec(%{ico: "00177041"})
      assert String.ends_with?(url, "/ekonomicke-subjekty/00177041")

      assert {:ok, {:post, search_url, %{"obchodniJmeno" => "Škoda"}}} =
               CzechAres.request_spec(%{obchodniJmeno: "Škoda"})

      assert String.ends_with?(search_url, "/ekonomicke-subjekty/vyhledat")
    end

    test "anything else is refused without a request" do
      assert {:error, {:invalid_ico, "123/../x"}} = CzechAres.request_spec(%{ico: "123/../x"})
      assert {:error, {:invalid_search_params, %{}}} = CzechAres.request_spec(%{})
    end
  end

  describe "answer/2" do
    test "a base record is wrapped in the search envelope" do
      record = %{"ico" => "00177041"}

      assert CzechAres.answer({:ok, record}, %{ico: "00177041"}) ==
               {:ok, %{"ekonomickeSubjekty" => [record]}}
    end

    test "a body that is neither a record nor a search answer is an error, not no results" do
      error_body = %{"kod" => "CHYBA_VSTUPU"}

      assert {:error, {:unexpected_response, ^error_body}} =
               CzechAres.answer({:ok, error_body}, %{ico: "00177041"})

      assert {:error, {:unexpected_response, ^error_body}} =
               CzechAres.answer({:ok, error_body}, %{obchodniJmeno: "Škoda"})
    end

    test "positive control: a search answer passes, a transport error stays an error" do
      found = %{"pocetCelkem" => 0}
      assert CzechAres.answer({:ok, found}, %{obchodniJmeno: "x"}) == {:ok, found}
      assert CzechAres.answer({:error, :timeout}, %{ico: "00177041"}) == {:error, :timeout}
    end
  end
end
