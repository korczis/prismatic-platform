defmodule PrismaticOsintSources.Adapters.Czech.AresTeslaV3Test do
  @moduledoc """
  Regression tests for GitLab #2122: `AresTesla` searched `GET
  /ekonomicke-subjekty-vyhledavani`, a path ARES does not have, expected the detail record
  wrapped in `ekonomickeSubjekty`, and read a `nazev` key the v3 record never carries, so it
  could not return a single company.

  The request body and the mapping are checked against captured ARES v3 answers in
  `test/support/fixtures/ares/` (see its README), without a request.
  """
  # async: false — one test resets and reads the global circuit breaker.
  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Czech.AresTesla

  @fixtures Path.expand("../../../support/fixtures/ares", __DIR__)

  defp json(name), do: @fixtures |> Path.join(name) |> File.read!() |> Jason.decode!()
  defp record(ico), do: json("ekonomicke_subjekty_#{ico}.json")

  describe "search_body/2" do
    test "a name is an obchodniJmeno filter of the v3 POST search" do
      assert AresTesla.search_body(" Škoda Auto ", 10) == %{
               "obchodniJmeno" => "Škoda Auto",
               "start" => 0,
               "pocet" => 10
             }
    end

    test "an eight-digit IČO is an ico filter" do
      assert AresTesla.search_body("00177041", 5) == %{
               "ico" => ["00177041"],
               "start" => 0,
               "pocet" => 5
             }
    end

    test "the page size is kept between 1 and 1000" do
      assert AresTesla.search_body("Škoda", 0)["pocet"] == 1
      assert AresTesla.search_body("Škoda", 5000)["pocet"] == 1000
    end
  end

  describe "a cut-off page is marked in the Source results and the tool answer" do
    test "each result carries ARES's total, and the tool reports it as total_count" do
      {:ok, companies, 12} =
        AresTesla.parse_search_response(json("vyhledat_skoda_121_pocet2.json"))

      for result <- AresTesla.format_results(companies, 12) do
        assert result.metadata.matches_total == 12
        assert result.metadata.truncated == true
      end

      answer = AresTesla.tool_result("Škoda", 2, companies, 12)
      assert answer.total_count == 12
      assert answer.truncated == true
      assert length(answer.results) == 2
    end

    test "positive control: a complete page carries no mark and total_count is the page" do
      {:ok, companies, 1} = AresTesla.parse_search_response(json("vyhledat_skoda_auto_121.json"))

      assert [result] = AresTesla.format_results(companies, 1)
      refute Map.has_key?(result.metadata, :matches_total)
      refute Map.has_key?(result.metadata, :truncated)

      answer = AresTesla.tool_result("Škoda Auto", 10, companies, 1)
      assert answer.total_count == 1
      assert answer.truncated == false
    end
  end

  describe "execute_tool/2 and the circuit breaker" do
    # The tool path called search_page/2 directly, so an open breaker did not stop it and an
    # ARES outage was asked again on every tool call.
    test "an open breaker answers :service_unavailable without a request" do
      AresTesla.reset_circuit_breaker()
      on_exit(fn -> AresTesla.reset_circuit_breaker() end)

      for _ <- 1..6, do: AresTesla.with_circuit_breaker(fn -> {:error, :outage} end)
      assert {:ok, :open} = AresTesla.circuit_breaker_status()

      assert AresTesla.execute_tool("Škoda Auto", limit: 5) == {:error, :service_unavailable}
    end
  end

  describe "search/2 on a query it refuses" do
    # The refusal used to run inside the circuit breaker, after the rate limiter: each one
    # spent a token and counted as a failure of ARES, so repeated bad input ended in
    # :rate_limited or an open breaker for valid searches.
    test "is answered before the rate limiter and the breaker, however often it comes" do
      AresTesla.reset_circuit_breaker()
      {:ok, _status} = AresTesla.circuit_breaker_status()

      for _ <- 1..8 do
        assert AresTesla.search("  ") == {:error, :empty_query}
        assert AresTesla.search(nil) == {:error, :invalid_query}
        assert AresTesla.execute_tool("  ", []) == {:error, :empty_query}
      end

      assert {:ok, :closed} = AresTesla.circuit_breaker_status()
    end
  end

  describe "parse_search_response/1 on captured search answers" do
    test "maps every subject of a page and keeps the total ARES stated" do
      assert {:ok, [skoda_auto, skoda], 12} =
               AresTesla.parse_search_response(json("vyhledat_skoda_121_pocet2.json"))

      assert skoda_auto.ico == "00177041"
      assert skoda_auto.name == "Škoda Auto a.s."
      assert skoda_auto.legal_form == "121"
      assert skoda_auto.legal_form_name == "Akciová společnost"
      assert skoda_auto.registration_date == ~D[1990-11-20]
      assert skoda_auto.state == nil

      assert skoda_auto.address.full_address ==
               "tř. Václava Klementa 869, Mladá Boleslav II, 29301 Mladá Boleslav"

      assert skoda.ico == "00213101"
      assert skoda.name == "ŠKODA a.s."
    end

    test "positive control: a complete page states as many matches as it holds" do
      assert {:ok, [%{ico: "00177041"}], 1} =
               AresTesla.parse_search_response(json("vyhledat_skoda_auto_121.json"))
    end

    test "nothing matched is an empty page, a list without pocetCelkem is an error" do
      assert AresTesla.parse_search_response(%{"pocetCelkem" => 0, "ekonomickeSubjekty" => []}) ==
               {:ok, [], 0}

      body = Map.delete(json("vyhledat_skoda_121_pocet2.json"), "pocetCelkem")
      assert AresTesla.parse_search_response(body) == {:error, :invalid_response}
    end

    test "the pre-v3 shape (a nazev key, no obchodniJmeno) is not a company" do
      subject = record("00177041") |> Map.delete("obchodniJmeno") |> Map.put("nazev", "Škoda")
      body = %{"pocetCelkem" => 1, "ekonomickeSubjekty" => [subject]}

      assert AresTesla.parse_search_response(body) == {:error, :invalid_response}
    end
  end

  describe "parse_detail_response/2" do
    test "the detail answer is the captured base record itself" do
      assert {:ok, company} = AresTesla.parse_detail_response(record("00177041"), "00177041")
      assert company.name == "Škoda Auto a.s."
      assert company.source_id == "00177041"
    end

    test "a record of another subject, or one wrapped in a search list, is not this company" do
      assert AresTesla.parse_detail_response(record("45317054"), "00177041") ==
               {:error, :invalid_response}

      wrapped = %{"pocetCelkem" => 1, "ekonomickeSubjekty" => [record("00177041")]}

      assert AresTesla.parse_detail_response(wrapped, "00177041") ==
               {:error, :invalid_response}
    end
  end
end
