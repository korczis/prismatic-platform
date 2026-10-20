defmodule Mix.Tasks.Prismatic.Registry.SearchTest do
  @moduledoc """
  Regression tests for `mix prismatic.registry.search` (GitLab #2093).

    * Any option raised `BadMapError`: `OptionParser.parse/2` returns a keyword
      list and the normalisers called `Map.get/2` on it.
    * No query raised `MatchError` (`{options, [query], _} = parse_args(args)`).
    * `--type business --ico` read keys the register client never returned.
    * `--format json` could not encode a result holding a tuple or a Decimal.
    * `--output` in a text format wrote "No data available" for a business
      lookup that had just printed the company.

  And for GitLab #2094:

    * item 11: `--registries`, `--parallel` and `--limit` were parsed and
      ignored. `--registries` now selects what `--type auto` reads and is
      refused for the other types; `--parallel` and `--limit` are gone.
      `--type property` sent a request that could only end in
      `:not_publicly_searchable`; it is refused before any request.
    * item 13: the comprehensive search labelled the public register
      "Justice.cz (Court Records)".
    * item 12: the public register client needs the Czech legal rate limiter,
      which the task (running without the application) has to start.

  And for GitLab #2122: an ARES search page that holds fewer subjects than
  its `pocetCelkem` is printed as incomplete, with the number ARES stated, in
  the business, comprehensive and person outputs.

  No socket is opened: ARES and the public register are `Req.Test` stubs
  serving captured answers (`Prismatic.OrJusticeFixtures`).
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Mix.Tasks.Prismatic.Registry.Search
  alias Prismatic.OrJusticeFixtures, as: Fixtures
  alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter

  @osint_supervisor Prismatic.Supervisors.OSINTSupervisor

  setup do
    previous_shell = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(previous_shell) end)
    :ok
  end

  # The captured ARES search page that states 12 matches and returns two
  # (`test/fixtures/ares/README.md`), byte for byte.
  @ares_truncated_page Path.expand("../../fixtures/ares/vyhledat_skoda_121_pocet2.json", __DIR__)

  defp ares_truncated_page(conn) do
    conn
    |> Plug.Conn.put_resp_content_type("application/json")
    |> Plug.Conn.send_resp(200, File.read!(@ares_truncated_page))
  end

  defp printed do
    receive do
      {:mix_shell, :info, [line]} -> [line | printed()]
    after
      0 -> []
    end
  end

  # Answers with `router` and reports every request's host to the test; the
  # searches run in other processes, so the pid is captured here.
  defp recording(router) do
    test_pid = self()

    fn conn ->
      send(test_pid, {:request_to, conn.host})
      router.(conn)
    end
  end

  defp hosts_asked do
    receive do
      {:request_to, host} -> [host | hosts_asked()]
    after
      0 -> []
    end
  end

  describe "parse_args/1" do
    test "options no longer raise BadMapError and normalise into one map" do
      assert {:ok, "25725882", options} =
               Search.parse_args(["25725882", "--type", "business", "--ico", "--format", "json"])

      assert %{type: :business, format: :json, ico: true, output: nil, verbose: false} = options
      assert options.timeout == 60_000
      assert options.registries == [:ares, :justice, :isir, :cuzk]
    end

    test "every documented option and alias is accepted" do
      assert {:ok, "q", options} =
               Search.parse_args([
                 "q",
                 "-t",
                 "person",
                 "-f",
                 "detailed",
                 "-o",
                 "out.txt",
                 "--timeout",
                 "5",
                 "-v"
               ])

      assert %{type: :person, format: :detailed, output: "out.txt", verbose: true} = options
      assert options.timeout == 5_000

      assert {:ok, "q", %{type: :auto, registries: [:ares, :isir]}} =
               Search.parse_args(["q", "-r", "ares, isir"])
    end

    test "--parallel and --limit are unknown options, not silently ignored ones" do
      assert {:error, "Unknown or malformed option: --parallel"} =
               Search.parse_args(["q", "--parallel"])

      assert {:error, "Unknown or malformed option: --limit"} =
               Search.parse_args(["q", "--limit", "5"])

      assert {:error, "Unknown or malformed option: -l"} = Search.parse_args(["q", "-l", "5"])
    end

    test "--registries outside --type auto is refused instead of silently ignored" do
      assert {:error, "--registries only applies to --type auto (got --type person)"} =
               Search.parse_args(["q", "--type", "person", "--registries", "ares"])

      assert {:error, "--registries only applies to --type auto (got --type business)"} =
               Search.parse_args(["q", "-t", "business", "-r", "justice"])
    end

    test "--type property is refused: ČÚZK has no public search" do
      assert {:error, "--type property cannot be searched: ČÚZK" <> _} =
               Search.parse_args(["Katlářská, Brno", "--type", "property"])
    end

    test "no query is an error message, not a MatchError" do
      assert {:error, "Missing search query"} = Search.parse_args([])
      assert {:error, "Missing search query"} = Search.parse_args(["--type", "business"])
      assert {:error, "Search query cannot be empty"} = Search.parse_args(["   "])

      assert {:error, "Expected one search query, got 2" <> _} =
               Search.parse_args(["Na", "REDACTED"])
    end

    test "invalid values are named, and never become atoms" do
      assert {:error, "Invalid type 'company'" <> _} =
               Search.parse_args(["q", "--type", "company"])

      assert {:error, "Invalid format 'xml'" <> _} = Search.parse_args(["q", "--format", "xml"])

      assert {:error, "Invalid registries: mojeid" <> _} =
               Search.parse_args(["q", "-r", "ares,mojeid"])

      assert {:error, "Timeout must be" <> _} = Search.parse_args(["q", "--timeout", "0"])

      assert {:error, "Unknown or malformed option: --frobnicate"} =
               Search.parse_args(["q", "--frobnicate"])

      assert_raise ArgumentError, fn -> String.to_existing_atom("mojeid_never_an_atom_2093") end
    end

    test "--ico without --type business is refused instead of silently ignored" do
      assert {:error, "--ico only applies to --type business (got --type auto)"} =
               Search.parse_args(["25725882", "--ico"])

      assert {:error, "--ico only applies to --type business (got --type person)"} =
               Search.parse_args(["25725882", "--ico", "--type", "person"])

      assert {:ok, _query, %{ico: true}} =
               Search.parse_args(["25725882", "--ico", "--type", "business"])
    end

    test "--help asks for the usage" do
      assert :help = Search.parse_args(["--help"])
    end
  end

  describe "run/1" do
    test "no query raises a usage error" do
      error = assert_raise Mix.Error, fn -> Search.run([]) end

      assert error.message =~ "Missing search query"
      assert error.message =~ "Usage: mix prismatic.registry.search QUERY [OPTIONS]"
    end

    test "--help prints the usage" do
      assert :ok = Search.run(["--help"])
      assert_received {:mix_shell, :info, [usage]}
      assert usage =~ "Usage: mix prismatic.registry.search QUERY [OPTIONS]"

      # --timeout is the deadline of each registry, not of the whole search.
      assert usage =~ "--timeout SECONDS  Seconds each registry gets"
      refute usage =~ "Search timeout in seconds"
    end

    test "a business IČO as JSON carries ARES and the public-register extract" do
      stub(&Fixtures.route/1)

      assert :ok = Search.run(["25725882", "--type", "business", "--ico", "--format", "json"])

      assert [json] = printed()
      result = Jason.decode!(json)

      assert result["ares"]["name"] == "REDACTED a.s."
      assert result["ares_error"] == nil
      assert result["justice"]["subjekt_id"] == "515574"
      assert result["justice"]["basic_info"]["legal_form"] == "Akciová společnost"
      assert result["justice"]["share_capital"] == %{"amount" => "350000000", "currency" => "CZK"}
      assert result["justice_error"] == nil

      assert [%{"name" => "Ing. KAREL SMYŠLENÝ", "function" => "Člen správní rady"}] =
               result["consolidated"]["statutory_representatives"]

      assert result["consolidated"]["court_registration"]["file_mark"] == "B 29579"
      assert result["search_metadata"]["type"] == "business"
    end

    test "a public register that cannot be read is shown as NOT READ, not as empty" do
      stub(fn
        %Plug.Conn{host: "or.justice.cz"} = conn -> Plug.Conn.send_resp(conn, 500, "")
        conn -> Fixtures.route(conn)
      end)

      assert :ok = Search.run(["25725882", "--type", "business", "--ico"])

      output = Enum.join(printed(), "\n")
      assert output =~ "Company: REDACTED a.s."
      assert output =~ "Public register (or.justice.cz): NOT READ ({:http_error, 500})"
    end

    test "ARES 404 does not hide what the public register returned" do
      stub(fn
        %Plug.Conn{host: "ares.gov.cz"} = conn -> Plug.Conn.send_resp(conn, 404, "")
        conn -> Fixtures.route(conn)
      end)

      assert :ok = Search.run(["25725882", "--type", "business", "--ico"])

      output = Enum.join(printed(), "\n")
      assert output =~ "ARES: NOT READ (:not_found)"
      assert output =~ "Name: REDACTED a.s."
      assert output =~ "File: B 29579, Městský soud v Praze"
    end

    test "both sources unreadable is a failure that says so" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 500, "") end)

      error =
        assert_raise Mix.Error, fn -> Search.run(["25725882", "--type", "business", "--ico"]) end

      assert error.message =~ "Search failed — the registries could not be read"
      refute error.message =~ "Not registered"
    end

    test "an IČO neither registry lists is \"not registered\", not a failed search" do
      # ARES answers 404 and the public register its zero-hit page.
      stub(&Fixtures.route/1)

      error =
        assert_raise Mix.Error, fn -> Search.run(["00000019", "--type", "business", "--ico"]) end

      assert error.message =~
               "Not registered: ARES and the public register (or.justice.cz) both answered and neither lists IČO 00000019."

      refute error.message =~ "Search failed"
    end

    @tag :tmp_dir
    test "--output saves exactly the summary that was printed", %{tmp_dir: tmp_dir} do
      stub(&Fixtures.route/1)
      path = Path.join(tmp_dir, "report.txt")

      assert :ok = Search.run(["25725882", "--type", "business", "--ico", "--output", path])

      lines = printed()
      saved = File.read!(path)

      assert List.last(lines) == "Results saved to: #{path}"
      assert saved == (lines |> Enum.drop(-1) |> Enum.join("\n")) <> "\n"
      assert saved =~ "Company: REDACTED a.s."
      assert saved =~ "• Ing. KAREL SMYŠLENÝ (Člen správní rady)"
      refute saved =~ "No data available"
    end

    @tag :tmp_dir
    test "--output with --format json saves the JSON", %{tmp_dir: tmp_dir} do
      stub(&Fixtures.route/1)
      path = Path.join(tmp_dir, "report.json")

      assert :ok =
               Search.run(["25725882", "-t", "business", "--ico", "-f", "json", "-o", path])

      assert path |> File.read!() |> Jason.decode!() |> get_in(["justice", "subjekt_id"]) ==
               "515574"
    end

    test "--format detailed prints both sources for a business IČO" do
      stub(&Fixtures.route/1)

      assert :ok = Search.run(["25725882", "--type", "business", "--ico", "--format", "detailed"])

      output = Enum.join(printed(), "\n")
      assert output =~ "=== DETAILED RESULTS ==="
      assert output =~ "Name: REDACTED a.s."
      assert output =~ "• Ing. KAREL SMYŠLENÝ"
      assert output =~ "Function: Člen správní rady"
      assert output =~ "From: 2025-03-12"
      assert output =~ "Share Capital: 350000000 CZK"
    end

    # Regression (GitLab #2094 item 4): ARES fields the record does not carry are nil, and
    # the detailed view ran Enum.each over a nil business_activities.
    test "--format detailed says what the ARES record lacks instead of raising on nil" do
      record = Fixtures.ares("25725882") |> Map.delete("czNace") |> Map.delete("seznamRegistraci")

      stub(fn
        %Plug.Conn{host: "ares.gov.cz"} = conn -> Req.Test.json(conn, record)
        conn -> Fixtures.route(conn)
      end)

      assert :ok = Search.run(["25725882", "--type", "business", "--ico", "--format", "detailed"])

      output = Enum.join(printed(), "\n")
      assert output =~ "Business Activities: not in the ARES record"
      assert output =~ "VAT Payer: unknown (not in the ARES record)"
    end

    test "a business name search lists what each register returned" do
      stub(fn
        %Plug.Conn{host: "ares.gov.cz"} = conn ->
          Req.Test.json(conn, %{
            "pocetCelkem" => 1,
            "ekonomickeSubjekty" => [Fixtures.ares("25725882")]
          })

        conn ->
          Fixtures.route(conn)
      end)

      assert :ok = Search.run(["REDACTED HOLDING", "--type", "business"])

      output = Enum.join(printed(), "\n")
      assert output =~ "ARES matches: 1"
      assert output =~ "• REDACTED a.s. (IČO: 25725882)"
      assert output =~ "Public register matches: 1"

      assert output =~
               "• REDACTED HOLDING, SE (IČO: 27927822) - Court: Městský soud v Praze - Status: registered"
    end

    test "a business name search cut off by ARES is printed as incomplete" do
      stub(fn
        %Plug.Conn{host: "ares.gov.cz"} = conn -> ares_truncated_page(conn)
        conn -> Fixtures.route(conn)
      end)

      assert :ok = Search.run(["Škoda", "--type", "business"])

      output = Enum.join(printed(), "\n")

      assert output =~
               "ARES matches: 2 (ARES stated 12; only the first ones were returned, " <>
                 "the list is incomplete)"

      assert output =~ "• Škoda Auto a.s. (IČO: 00177041)"
    end

    test "--type property raises before any request is sent" do
      stub(recording(&Fixtures.route/1))

      error =
        assert_raise Mix.Error, fn -> Search.run(["Katlářská, Brno", "--type", "property"]) end

      assert error.message =~ "--type property cannot be searched"
      assert error.message =~ "paid ČÚZK WSDP access"
      assert hosts_asked() == []
    end

    # Regression (GitLab #2094 item 12): the task runs without the application,
    # so OSINTSupervisor's limiter is not there; the public register client
    # refuses to send a request without it.
    test "starts the Czech legal rate limiter when it is not running" do
      if Process.whereis(RateLimiter) do
        :ok = Supervisor.terminate_child(@osint_supervisor, RateLimiter)
        on_exit(&restore_supervised_rate_limiter/0)
      end

      refute Process.whereis(RateLimiter)
      stub(&Fixtures.route/1)

      assert :ok = Search.run(["25725882", "--type", "business", "--ico"])

      assert is_pid(Process.whereis(RateLimiter))
      output = Enum.join(printed(), "\n")
      assert output =~ "File: B 29579, Městský soud v Praze"
      refute output =~ "NOT READ"
    end
  end

  # Stops the limiter the task started and gives the application its own back.
  defp restore_supervised_rate_limiter do
    case Process.whereis(RateLimiter) do
      nil ->
        :ok

      pid ->
        ref = Process.monitor(pid)
        Process.exit(pid, :kill)

        receive do
          {:DOWN, ^ref, :process, ^pid, _reason} -> :ok
        after
          5_000 -> raise "the rate limiter started by the task did not stop"
        end
    end

    {:ok, _pid} = Supervisor.restart_child(@osint_supervisor, RateLimiter)
  end

  describe "run/1 with the default --type auto (regression)" do
    defp comprehensive(%Plug.Conn{host: "ares.gov.cz", method: "POST"} = conn) do
      Req.Test.json(conn, %{
        "pocetCelkem" => 1,
        "ekonomickeSubjekty" => [Fixtures.ares("25725882")]
      })
    end

    defp comprehensive(%Plug.Conn{host: "or.justice.cz"} = conn), do: Fixtures.route(conn)

    defp comprehensive(%Plug.Conn{host: "isir.justice.cz"} = conn),
      do: Plug.Conn.send_resp(conn, 500, "")

    defp comprehensive(conn), do: Plug.Conn.send_resp(conn, 404, "")

    test "the summary names the registries that answered and those that did not, and no risk level" do
      stub(&comprehensive/1)

      assert :ok = Search.run(["REDACTED HOLDING"])
      output = Enum.join(printed(), "\n")

      assert output =~
               "Registries answered: ARES (Business Registry), Justice.cz (Public Register)"

      assert output =~ "Registries NOT read: ISIR (Insolvency Registry), ČÚZK (Property Registry)"
      assert output =~ "Total matches in the registries that answered: 2"
      assert output =~ "No risk level is computed"
      assert output =~ "ARES (Business Registry): 1 results"
      assert output =~ "ISIR (Insolvency Registry): Error - {:api_error, 500}"

      refute output =~ "Risk level:"
      refute output =~ "Confidence:"
    end

    test "--registries reads only the registries named" do
      stub(recording(&comprehensive/1))

      assert :ok = Search.run(["REDACTED HOLDING", "--registries", "ares"])
      output = Enum.join(printed(), "\n")

      assert output =~ "Registries answered: ARES (Business Registry)\n"
      assert output =~ "Registries NOT read: none"
      assert output =~ "ARES (Business Registry): 1 results"
      refute output =~ "Justice.cz"
      refute output =~ "ISIR"

      asked = hosts_asked()
      assert "ares.gov.cz" in asked
      refute "or.justice.cz" in asked
      refute "isir.justice.cz" in asked
    end

    test "--format detailed prints every registry instead of raising KeyError" do
      stub(&comprehensive/1)

      assert :ok = Search.run(["REDACTED HOLDING", "--format", "detailed"])
      output = Enum.join(printed(), "\n")

      assert output =~ "=== DETAILED RESULTS ==="
      assert output =~ "ARES REGISTRY:"
      assert output =~ "• REDACTED a.s. (IČO: 25725882"
      assert output =~ "JUSTICE REGISTRY:"

      assert output =~
               "• REDACTED HOLDING, SE (IČO: 27927822) - Court: Městský soud v Praze - Status: registered"

      assert output =~ "ISIR REGISTRY:"
      assert output =~ "Error: {:api_error, 500}"
    end

    # The task's own deadline equalled the per-registry one and started
    # first, so it always fired first: it killed the whole search and raised
    # "Search failed", discarding the registries that had answered.
    @tag :capture_log
    test "a registry past --timeout is not read; the registries that answered are still shown" do
      stub(fn
        %Plug.Conn{host: "isir.justice.cz"} = conn ->
          receive do
            :never_sent -> conn
          after
            30_000 -> Plug.Conn.send_resp(conn, 200, "")
          end

        conn ->
          comprehensive(conn)
      end)

      assert :ok = Search.run(["REDACTED HOLDING", "--registries", "ares,isir", "--timeout", "2"])
      output = Enum.join(printed(), "\n")

      assert output =~ "Registries answered: ARES (Business Registry)\n"
      assert output =~ "Registries NOT read: ISIR (Insolvency Registry)"
      assert output =~ "ARES (Business Registry): 1 results"
      assert output =~ "ISIR (Insolvency Registry): Error - :timeout"
    end

    test "an ISIR list cut off at 50 is printed as incomplete" do
      stub(fn
        %Plug.Conn{host: "isir.justice.cz"} = conn ->
          Req.Test.html(conn, Fixtures.isir_page(60, 50))

        conn ->
          comprehensive(conn)
      end)

      assert :ok = Search.run(["Sberbank", "--registries", "isir"])
      output = Enum.join(printed(), "\n")

      assert output =~
               "ISIR (Insolvency Registry): 50 results (ISIR stated 60; only the first ones " <>
                 "were returned, the list is incomplete)"

      assert output =~ "ISIR's list is incomplete; the total counts only the debtors it returned."
      assert output =~ "Insolvency records found (50 returned of 60 stated; incomplete)"
    end

    test "an ARES list cut off by pocetCelkem is printed as incomplete" do
      stub(fn
        %Plug.Conn{host: "ares.gov.cz"} = conn -> ares_truncated_page(conn)
        conn -> comprehensive(conn)
      end)

      assert :ok = Search.run(["Škoda", "--registries", "ares"])
      output = Enum.join(printed(), "\n")

      assert output =~
               "ARES (Business Registry): 2 results (ARES stated 12; only the first ones " <>
                 "were returned, the list is incomplete)"

      assert output =~
               "ARES's list is incomplete; the total counts only the subjects it returned."

      assert output =~
               "Business registrations found in ARES (2 returned of 12 stated; incomplete)"
    end

    test "positive control: a complete ARES list carries no incompleteness note" do
      stub(&comprehensive/1)

      assert :ok = Search.run(["REDACTED HOLDING", "--registries", "ares"])
      output = Enum.join(printed(), "\n")

      assert output =~ "ARES (Business Registry): 1 results\n"
      refute output =~ "ARES's list is incomplete"
      refute output =~ "ARES stated"
    end

    test "--format json encodes the comprehensive result, error tuples included" do
      stub(&comprehensive/1)

      assert :ok = Search.run(["REDACTED HOLDING", "--format", "json"])
      assert [json] = printed()
      result = Jason.decode!(json)

      assert result["summary"]["registries_answered"] == ["ares", "justice"]
      assert result["isir"]["reason"] == ["api_error", 500]
      refute Map.has_key?(result["summary"], "risk_level")
    end
  end

  describe "run/1 --type person (regression)" do
    test "prints what was found and which sources were not read, and no risk verdict" do
      stub(
        recording(fn
          %Plug.Conn{host: "ares.gov.cz"} = conn ->
            Req.Test.json(conn, %{
              "pocetCelkem" => 1,
              "ekonomickeSubjekty" => [Fixtures.ares("25725882")]
            })

          %Plug.Conn{host: "isir.justice.cz"} = conn ->
            Plug.Conn.send_resp(conn, 500, "")

          conn ->
            Plug.Conn.send_resp(conn, 404, "")
        end)
      )

      assert :ok = Search.run(["REDACTED", "--type", "person"])
      output = Enum.join(printed(), "\n")

      assert output =~ "Business connections: 1"
      assert output =~ "ISIR (Insolvency Registry): NOT READ ({:api_error, 500})"

      # Regression (GitLab #2094 item 13): in a person search :justice is the
      # InfoSoud court-decision lookup, not the public register. GitLab #2124:
      # that lookup is not implemented and is printed as not checked, never
      # as "no court records".
      assert output =~
               "Justice.cz (Court Decisions, InfoSoud): NOT CHECKED (this lookup is not " <>
                 "implemented; the source says nothing about the person)"

      refute output =~ "Court records:"
      assert_received {:request_to, "ares.gov.cz"}
      refute_received {:request_to, "infosoud.justice.cz"}
      refute output =~ "Public Register"
      refute output =~ "Risk Assessment"
      refute output =~ "risk: low"
    end

    @tag :capture_log
    test "a source past --timeout is not read; the sources that answered are still shown" do
      stub(fn
        %Plug.Conn{host: "ares.gov.cz"} = conn ->
          Req.Test.json(conn, %{
            "pocetCelkem" => 1,
            "ekonomickeSubjekty" => [Fixtures.ares("25725882")]
          })

        %Plug.Conn{host: "isir.justice.cz"} = conn ->
          receive do
            :never_sent -> conn
          after
            30_000 -> Plug.Conn.send_resp(conn, 200, "")
          end

        conn ->
          Plug.Conn.send_resp(conn, 404, "")
      end)

      assert :ok = Search.run(["REDACTED", "--type", "person", "--timeout", "2"])
      output = Enum.join(printed(), "\n")

      assert output =~ "Business connections: 1"
      assert output =~ "ISIR (Insolvency Registry): NOT READ (:timeout)"
    end

    test "an ISIR list cut off at 50 is printed as incomplete" do
      stub(fn
        %Plug.Conn{host: "isir.justice.cz"} = conn ->
          Req.Test.html(conn, Fixtures.isir_page(60, 50))

        conn ->
          Plug.Conn.send_resp(conn, 404, "")
      end)

      assert :ok = Search.run(["Martin Pavlík", "--type", "person"])
      output = Enum.join(printed(), "\n")

      assert output =~
               "Insolvency records: 50 (ISIR stated 60; only the first ones were returned, " <>
                 "the list is incomplete)"
    end

    test "business connections cut off by ARES are printed as incomplete" do
      stub(fn
        %Plug.Conn{host: "ares.gov.cz"} = conn -> ares_truncated_page(conn)
        conn -> Plug.Conn.send_resp(conn, 404, "")
      end)

      assert :ok = Search.run(["Škoda", "--type", "person"])
      output = Enum.join(printed(), "\n")

      assert output =~
               "Business connections: 2 (ARES stated 12; only the first ones were returned, " <>
                 "the list is incomplete)"
    end
  end
end
