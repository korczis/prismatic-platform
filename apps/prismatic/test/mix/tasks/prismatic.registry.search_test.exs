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

  No socket is opened: ARES and the public register are `Req.Test` stubs
  serving captured answers (`Prismatic.OrJusticeFixtures`).
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Mix.Tasks.Prismatic.Registry.Search
  alias Prismatic.OrJusticeFixtures, as: Fixtures

  setup do
    previous_shell = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(previous_shell) end)
    :ok
  end

  defp printed do
    receive do
      {:mix_shell, :info, [line]} -> [line | printed()]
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
                 "-r",
                 "ares, isir",
                 "--timeout",
                 "5",
                 "--no-parallel",
                 "-v",
                 "-l",
                 "3"
               ])

      assert %{type: :person, format: :detailed, output: "out.txt", verbose: true} = options
      assert options.registries == [:ares, :isir]
      assert options.timeout == 5_000
      assert options.parallel == false
      assert options.limit == 3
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

    test "an option without effect is announced instead of silently ignored" do
      stub(&Fixtures.route/1)

      assert :ok = Search.run(["25725882", "--type", "business", "--ico", "--limit", "5"])

      assert_received {:mix_shell, :error, [note]}
      assert note =~ "--limit is accepted but has no effect"
    end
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

      assert output =~ "Registries answered: ARES (Business Registry), Justice.cz (Court Records)"
      assert output =~ "Registries NOT read: ISIR (Insolvency Registry), ČÚZK (Property Registry)"
      assert output =~ "Total matches in the registries that answered: 2"
      assert output =~ "No risk level is computed"
      assert output =~ "ARES (Business Registry): 1 results"
      assert output =~ "ISIR (Insolvency Registry): Error - {:api_error, 500}"

      refute output =~ "Risk level:"
      refute output =~ "Confidence:"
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
      stub(fn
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

      assert :ok = Search.run(["REDACTED", "--type", "person"])
      output = Enum.join(printed(), "\n")

      assert output =~ "Business connections: 1"
      assert output =~ "ISIR (Insolvency Registry): NOT READ ({:api_error, 500})"
      refute output =~ "Risk Assessment"
      refute output =~ "risk: low"
    end
  end
end
