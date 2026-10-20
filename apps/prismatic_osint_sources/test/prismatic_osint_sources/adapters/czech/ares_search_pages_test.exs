defmodule PrismaticOsintSources.Adapters.Czech.AresSearchPagesTest do
  @moduledoc """
  Regression tests for GitLab #2122.

    * `Ares.search_by_name/2` asked ARES for `:limit` subjects and never read `pocetCelkem`,
      so the first page of a longer list read as every match. A shorter page is now
      `{:partial, page, total}`; `Ares.search/2`, `Res.search/2` and `Rzp.search/2` keep
      their Source contract and mark each result with `matches_total` / `truncated`.
    * `Ares.search_by_person/2` sent a `jmeno` key, which ARES ignores: every request was
      answered `400 VSTUP_PRAZDNY`. It now answers `{:error, :not_publicly_searchable}`
      without a request.

  ARES is answered through the adapter's `:ares_req_options` seam with the captured bodies
  in `test/support/fixtures/ares/` (see its README), byte for byte; no socket is opened.
  """
  use ExUnit.Case, async: false

  # The Source searches draw on the shared `czech_ares` token bucket; a refusal there is
  # the limiter working, so it is waited out (see the helper's moduledoc).
  import PrismaticOsintSources.AresTestHelper

  alias PrismaticOsintSources.Adapters.Czech.{Ares, AresCommon, Res, Rzp}

  @fixtures Path.expand("../../../support/fixtures/ares", __DIR__)
  @truncated "vyhledat_skoda_121_pocet2.json"
  @complete "vyhledat_skoda_auto_121.json"

  defp raw(name), do: @fixtures |> Path.join(name) |> File.read!()

  # Answers every ARES request with the captured body `name` and reports each request to
  # the test process.
  defp answer_with(name) do
    test_pid = self()
    body = raw(name)

    adapter = fn request ->
      send(test_pid, {:ares_request, request.method, request.url.path})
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

  describe "search_result/1 on captured search answers" do
    test "a page shorter than its pocetCelkem is {:partial, page, total}" do
      assert {:partial, [skoda_auto, skoda], 12} =
               Ares.search_result({:ok, Jason.decode!(raw(@truncated))})

      assert skoda_auto.ico == "00177041"
      assert skoda_auto.name == "Škoda Auto a.s."
      assert skoda.ico == "00213101"
    end

    test "positive control: a page that holds every match is {:ok, subjects}" do
      assert {:ok, [%{ico: "00177041"}]} =
               Ares.search_result({:ok, Jason.decode!(raw(@complete))})
    end

    test "an empty page under a positive pocetCelkem is an error, not 0 of N" do
      body = %{"pocetCelkem" => 12, "ekonomickeSubjekty" => []}

      assert {:error, {:unexpected_response, _}} = Ares.search_result({:ok, body})
    end

    test "a list without pocetCelkem cannot say it is complete and is an error" do
      body = @truncated |> raw() |> Jason.decode!() |> Map.delete("pocetCelkem")

      assert {:error, {:unexpected_response, _}} = Ares.search_result({:ok, body})
    end
  end

  describe "search_by_name/2" do
    test "POSTs the name search and answers a cut-off page as {:partial, page, total}" do
      answer_with(@truncated)

      assert {:partial, [_, _], 12} = Ares.search_by_name("Škoda", limit: 2)

      assert_received {:ares_request, :post,
                       "/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/vyhledat"}
    end
  end

  describe "Source searches keep {:ok, results} and say the page is cut off" do
    test "Ares.search/2 marks each result with the total ARES stated" do
      answer_with(@truncated)

      assert {:ok, [_, _] = results} =
               with_ares_capacity(fn -> Ares.search("Škoda", limit: 2) end)

      for result <- results do
        assert result.metadata.matches_total == 12
        assert result.metadata.truncated == true
      end
    end

    test "Res.search/2 carries the page through its circuit breaker and marks it" do
      answer_with(@truncated)

      assert {:ok, [_, _] = results} =
               with_ares_capacity(fn -> Res.search("Škoda", limit: 2) end)

      assert Enum.all?(results, &(&1.metadata.matches_total == 12 and &1.metadata.truncated))
    end

    test "Rzp.search/2 by name carries the page through its circuit breaker and marks it" do
      answer_with(@truncated)

      assert {:ok, [_, _] = results} =
               with_ares_capacity(fn -> Rzp.search("Škoda", type: :name, limit: 2) end)

      assert Enum.all?(results, &(&1.metadata.matches_total == 12 and &1.metadata.truncated))

      assert {:partial, [_, _], 12} =
               with_ares_capacity(fn -> Rzp.search_by_name("Škoda", limit: 2) end)
    end

    test "positive control: a complete page carries no truncation mark" do
      answer_with(@complete)

      assert {:ok, [result]} = with_ares_capacity(fn -> Ares.search("Škoda Auto", limit: 10) end)
      refute Map.has_key?(result.metadata, :matches_total)
      refute Map.has_key?(result.metadata, :truncated)
    end
  end

  # `Ares.search_by_name/2`, `Rzp.search_by_name/2` and `Rzp.search_by_person/2` answer
  # `{:partial, page, total}` for a cut-off page, and `Ares.search_by_person/2` is always an
  # error. Each lib caller below handles that (GitLab #2122); a new caller fails this test
  # until it does and is listed here. Lines that are comments or doc examples are skipped,
  # and so are the defining module and `PrismaticWeb.CzechLegal.Clients.Ares` (another
  # client with its own search, whose moduledoc shows `Ares.search_by_name/1`).
  describe "callers of the ARES name and person searches" do
    @apps_dir Path.expand("../../../../..", __DIR__)
    @call ~r/\b(Ares|Rzp)\.search_by_(name|person)\(/
    @dynamic ~r/function_exported\?\(\w+, :search_by_(name|person)/
    @not_callers [
      "prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech/ares.ex",
      "prismatic_web/lib/prismatic_web/czech_legal/clients/ares.ex"
    ]
    @handled [
      # `safe_person_search/2` over `Ares` and other adapters; any error is "not checked".
      "prismatic_osint_sources/lib/prismatic_osint_sources/domains/czech_legal.ex",
      "prismatic_cer/lib/prismatic_cer/osint/supplier_risk.ex",
      "prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech/res.ex",
      "prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech/rzp.ex",
      "prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/fingerprinting/" <>
        "company_resolver.ex"
    ]

    test "every lib caller is one that handles a partial page or an error" do
      callers =
        for path <- Path.wildcard(Path.join(@apps_dir, "*/lib/**/*.{ex,exs}")),
            relative <- [Path.relative_to(path, @apps_dir)],
            relative not in @not_callers,
            path |> File.read!() |> String.split("\n") |> Enum.any?(&calls_search?/1),
            do: relative

      assert Enum.sort(callers) == Enum.sort(@handled)
    end

    defp calls_search?(line) do
      code? = not (line =~ ~r/^\s*#/ or line =~ "iex>")
      code? and (line =~ @call or line =~ @dynamic)
    end
  end

  describe "search_by_person/2" do
    test "ARES ignores jmeno: the captured answer is 400 VSTUP_PRAZDNY (an empty filter)" do
      assert AresCommon.classify_400(raw("vyhledat_jmeno_400.json")) == :empty_query
    end

    test "is not publicly searchable and sends no request" do
      answer_with(@truncated)

      assert Ares.search_by_person("Jan Novák") == {:error, :not_publicly_searchable}
      assert Ares.search_by_person("Jan Novák", limit: 5) == {:error, :not_publicly_searchable}
      refute_received {:ares_request, _method, _path}
    end
  end
end
