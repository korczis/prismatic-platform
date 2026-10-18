defmodule Prismatic.Registries.IsirPersonSearchOfflineTest do
  @moduledoc """
  Regression (GitLab #2094 item 5): a person lookup put the whole name into
  ISIR's surname field (`nazev_osoby`), so "Martin Pavlík" was searched as a
  surname nobody has and ISIR answered a stated zero — a clean-looking result
  for a query it was never asked. ISIR's form has a separate first-name field,
  `jmeno_osoby` ("Jméno fyzické osoby", read from the public form on
  2026-10-18).

  The stub below answers the person page only when the surname and the first
  name arrive in their own fields, and the genuine zero-debtor page otherwise,
  exactly like the register. No socket is opened.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.Registries.CzechRegistryClient
  alias Prismatic.Registries.JusticeClient

  defp person_page,
    do: Fixtures.isir_person_page("Martin Pavlík", "01.02.1980", "Brno, Kotlářská 12")

  # Answers like ISIR: the person's page for surname "Pavlík" with first name
  # "Martin", the stated-zero page for anything else. Every query is reported
  # to the test process.
  defp isir(test_pid) do
    fn %Plug.Conn{host: "isir.justice.cz"} = conn ->
      query = URI.decode_query(conn.query_string)
      send(test_pid, {:isir_query, conn.request_path, query})

      case query do
        %{"nazev_osoby" => "Pavlík", "jmeno_osoby" => "Martin"} ->
          Req.Test.html(conn, person_page())

        _other ->
          Req.Test.html(conn, Fixtures.isir("lustrace_ic_25725882_zero_debtors.html"))
      end
    end
  end

  defp route(test_pid) do
    isir = isir(test_pid)

    fn
      %Plug.Conn{host: "isir.justice.cz"} = conn -> isir.(conn)
      conn -> Plug.Conn.send_resp(conn, 404, "")
    end
  end

  describe "JusticeClient.search_person_insolvency_page/1" do
    test "sends first name and surname in their own fields and finds the debtor" do
      stub(route(self()))

      assert {:ok, %{entries: [debtor], stated_count: 1, truncated: false}} =
               JusticeClient.search_person_insolvency_page("Martin Pavlík")

      assert_received {:isir_query, "/isir/ueu/vysledek_lustrace.do", query}

      assert query == %{
               "nazev_osoby" => "Pavlík",
               "jmeno_osoby" => "Martin",
               "aktualnost" => "AKTUALNI_I_UKONCENA",
               "rowsAtOnce" => "50"
             }

      assert debtor.debtor == "Martin Pavlík"
      assert debtor.birth_info == "/ 01.02.1980"
      assert debtor.address == "Brno, Kotlářská 12"
      assert debtor.case_number == "MSPH 95 INS 12575 / 2022"
      assert debtor.status == "Prohlášený konkurs"
    end

    test "an explicit {first_name, surname} is sent as given" do
      stub(route(self()))

      assert {:ok, %{entries: [_debtor]}} =
               JusticeClient.search_person_insolvency_page({"Martin", "Pavlík"})

      assert_received {:isir_query, _path,
                       %{"nazev_osoby" => "Pavlík", "jmeno_osoby" => "Martin"}}

      # A two-word surname survives only in the explicit form.
      assert {:ok, %{entries: []}} =
               JusticeClient.search_person_insolvency_page({"Jana", "Nováková Svobodová"})

      assert_received {:isir_query, _path,
                       %{"nazev_osoby" => "Nováková Svobodová", "jmeno_osoby" => "Jana"}}
    end

    test "titles are dropped before the split" do
      stub(route(self()))

      assert {:ok, %{entries: [_debtor]}} =
               JusticeClient.search_person_insolvency_page("Ing. Martin Pavlík, Ph.D.")

      assert_received {:isir_query, _path,
                       %{"nazev_osoby" => "Pavlík", "jmeno_osoby" => "Martin"}}
    end

    test "a single word is a surname and no first name is sent" do
      stub(route(self()))

      assert {:ok, %{entries: [], stated_count: 0}} =
               JusticeClient.search_person_insolvency_page("Pavlík")

      assert_received {:isir_query, _path, query}
      assert query["nazev_osoby"] == "Pavlík"
      refute Map.has_key?(query, "jmeno_osoby")
    end

    test "a name with no surname left is an error and nothing is sent" do
      stub(route(self()))

      for name <- ["", "   ", "Ing.", {"Martin", " "}] do
        assert {:error, :invalid_person_name} = JusticeClient.search_person_insolvency_page(name)
      end

      refute_received {:isir_query, _path, _query}
    end

    test "a company name still goes whole into the surname field" do
      stub(route(self()))

      assert {:ok, %{entries: []}} = JusticeClient.search_insolvency_page("Sberbank CZ, a.s.")

      assert_received {:isir_query, _path, query}
      assert query["nazev_osoby"] == "Sberbank CZ, a.s."
      refute Map.has_key?(query, "jmeno_osoby")
    end
  end

  # Review finding P2-2 (#2094): with three or more words the surname may be
  # the last word or the last two; searching only one answers a stated zero
  # for the other.
  describe "compound surnames" do
    defp answer(test_pid, pages) do
      stub(fn conn ->
        query = URI.decode_query(conn.query_string)
        send(test_pid, {:isir_query, query})

        case pages.({query["jmeno_osoby"], query["nazev_osoby"]}) do
          {:status, status} -> Plug.Conn.send_resp(conn, status, "")
          nil -> Req.Test.html(conn, Fixtures.isir("lustrace_ic_25725882_zero_debtors.html"))
          html -> Req.Test.html(conn, html)
        end
      end)
    end

    defp jana_page,
      do: Fixtures.isir_person_page("Jana Nováková Svobodová", "03.04.1975", "Praha 4, Zelená 7")

    test "both splits are searched and a debtor under the two-word surname is found" do
      answer(self(), fn
        {"Jana", "Nováková Svobodová"} -> jana_page()
        _other -> nil
      end)

      assert {:ok, %{entries: [debtor], stated_count: 1, truncated: false, queries: queries}} =
               JusticeClient.search_person_insolvency_page("Jana Nováková Svobodová")

      assert debtor.debtor == "Jana Nováková Svobodová"
      assert queries == [{"Jana Nováková", "Svobodová"}, {"Jana", "Nováková Svobodová"}]

      assert_received {:isir_query,
                       %{"jmeno_osoby" => "Jana Nováková", "nazev_osoby" => "Svobodová"}}

      assert_received {:isir_query,
                       %{"jmeno_osoby" => "Jana", "nazev_osoby" => "Nováková Svobodová"}}
    end

    test "a debtor both queries find is listed and counted once" do
      answer(self(), fn _both -> jana_page() end)

      assert {:ok, %{entries: [_one], stated_count: 1}} =
               JusticeClient.search_person_insolvency_page("Jana Nováková Svobodová")
    end

    test "if either query fails the search is that error, not half an answer" do
      answer(self(), fn
        {"Jana", "Nováková Svobodová"} -> {:status, 500}
        _other -> nil
      end)

      assert {:error, {:api_error, 500}} =
               JusticeClient.search_person_insolvency_page("Jana Nováková Svobodová")
    end

    test "a suffix with a full stop is dropped, leaving one query" do
      answer(self(), fn _any -> nil end)

      assert {:ok, %{queries: [{"John", "Smith"}]}} =
               JusticeClient.search_person_insolvency_page("John Smith Jr.")

      assert_received {:isir_query, %{"jmeno_osoby" => "John", "nazev_osoby" => "Smith"}}
      refute_received {:isir_query, _second}
    end
  end

  # Review finding (#2094): a natural person's name was logged at info level.
  # Capture includes debug lines, so the name must not appear at any level.
  describe "no person name in the log" do
    # CzechRegistryClient.search_person/1 is not run here: AresClient (owned by
    # another change) still logs the name, which this test cannot fix.
    test "JusticeClient person searches log no name" do
      stub(route(self()))

      log =
        ExUnit.CaptureLog.capture_log(fn ->
          {:ok, _page} = JusticeClient.search_person_insolvency_page("Martin Pavlík")
          {:ok, _page} = JusticeClient.search_person_insolvency_page({"Martin", "Pavlík"})
          {:ok, _page} = JusticeClient.search_person_insolvency_page("Pavlík")
        end)

      assert log =~ "ISIR person search"
      refute log =~ "Pavlík"
      refute log =~ "Martin"
    end
  end

  describe "CzechRegistryClient.search_person/1" do
    test "finds the person's insolvency in ISIR" do
      stub(route(self()))

      assert {:ok, result} = CzechRegistryClient.search_person("Martin Pavlík")

      refute :isir in result.sources_failed
      assert [%{debtor: "Martin Pavlík", registry: "ISIR"}] = result.insolvency_records
      assert result.insolvency_stated_count == 1
      assert result.insolvency_truncated == false

      assert_received {:isir_query, _path,
                       %{"nazev_osoby" => "Pavlík", "jmeno_osoby" => "Martin"}}
    end
  end
end
