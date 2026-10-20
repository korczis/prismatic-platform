defmodule PrismaticOsintSources.Adapters.Czech.PodnikatelAresSearchTest do
  @moduledoc """
  Regression tests for the ARES name search inside `Podnikatel.search/2` (GitLab #2122).

    * It sent `maxPocet`, which ARES does not read (the page size is `pocet`), so the
      caller's limit was ignored.
    * It never read `pocetCelkem`, so the first page of a longer list read as every match.
      The Source answer stays `{:ok, results}`; each result of a cut-off page now carries
      `matches_total` and `truncated: true` in its metadata.
    * Any 200 body that was not a search result became `{:ok, []}`, "no businesses" for a
      search that was not read. It is now an error.

  ARES is answered through the `:ares_req_options` seam with the captured bodies in
  `test/support/fixtures/ares/` (see its README); no socket is opened.
  """
  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Czech.Podnikatel

  @fixtures Path.expand("../../../support/fixtures/ares", __DIR__)
  @truncated "vyhledat_skoda_121_pocet2.json"
  @complete "vyhledat_skoda_auto_121.json"

  # The error cases count as failures in the adapter's circuit breaker; each test starts
  # from a closed one so the order of the tests does not matter. The reset is a cast; the
  # status call after it returns once the breaker has processed it.
  setup do
    Podnikatel.reset_circuit_breaker()
    {:ok, _status} = Podnikatel.circuit_breaker_status()
    :ok
  end

  defp raw(name), do: @fixtures |> Path.join(name) |> File.read!()

  # Answers every ARES request with `body` (raw JSON, or a term as Req hands over a decoded
  # answer) and reports each request body to the test.
  defp answer_with(body) do
    test_pid = self()

    adapter = fn request ->
      send(test_pid, {:ares_request, request.method, IO.iodata_to_binary(request.body)})
      {request, Req.Response.new(status: 200, body: body)}
    end

    previous = Application.fetch_env(:prismatic_osint_sources, :ares_req_options)
    Application.put_env(:prismatic_osint_sources, :ares_req_options, adapter: adapter)

    on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(:prismatic_osint_sources, :ares_req_options, value)
        :error -> Application.delete_env(:prismatic_osint_sources, :ares_req_options)
      end
    end)
  end

  test "sends the caller's limit as pocet, the key ARES reads" do
    answer_with(raw(@complete))

    assert {:ok, _} = Podnikatel.search("Škoda Auto", limit: 7)

    assert_received {:ares_request, :post, body}
    assert %{"obchodniJmeno" => "Škoda Auto", "pocet" => 7} = decoded = Jason.decode!(body)
    refute Map.has_key?(decoded, "maxPocet")
  end

  test "a cut-off page keeps {:ok, results} and marks each result with ARES's total" do
    answer_with(raw(@truncated))

    assert {:ok, [_, _] = results} = Podnikatel.search("Škoda", limit: 2)

    for result <- results do
      assert result.metadata.matches_total == 12
      assert result.metadata.truncated == true
    end
  end

  test "positive control: a complete page carries no truncation mark" do
    answer_with(raw(@complete))

    assert {:ok, [result]} = Podnikatel.search("Škoda Auto", limit: 10)
    assert result.source_id == "00177041"
    refute Map.has_key?(result.metadata, :matches_total)
    refute Map.has_key?(result.metadata, :truncated)
  end

  # Given as decoded terms, the way Req hands over a JSON answer it has decoded.
  test "a 200 body that is not a search result is an error, never no businesses" do
    for body <- [%{"pocetCelkem" => 3}, %{"kod" => "CHYBA"}, []] do
      answer_with(body)

      assert {:error, {:unexpected_response, _}} = Podnikatel.search("Škoda", limit: 2)
    end
  end

  test "a list without pocetCelkem cannot say it is complete and is an error" do
    body = @truncated |> raw() |> Jason.decode!() |> Map.delete("pocetCelkem")

    assert {:error, {:unexpected_response, _}} =
             Podnikatel.ares_search_answer({:ok, %{status: 200, body: body}})
  end

  test "an empty page under a positive pocetCelkem is an error" do
    assert {:error, {:unexpected_response, _}} =
             Podnikatel.ares_search_answer(
               {:ok, %{status: 200, body: %{"pocetCelkem" => 12, "ekonomickeSubjekty" => []}}}
             )
  end

  test "pocetCelkem 0 is the only empty answer" do
    assert {:ok, {[], 0}} =
             Podnikatel.ares_search_answer(
               {:ok, %{status: 200, body: %{"pocetCelkem" => 0, "ekonomickeSubjekty" => []}}}
             )
  end
end
