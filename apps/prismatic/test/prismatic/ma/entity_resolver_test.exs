defmodule Prismatic.MA.EntityResolverTest do
  @moduledoc """
  Regression tests for `Prismatic.MA.EntityResolver` (GitLab #2093).

  The resolver reported `{:error, :not_found}` for every company because the
  register client parsed zero rows from every page. These tests run it against
  captured live pages (`Prismatic.OrJusticeFixtures`) through a `Req.Test`
  stub, and pin the distinction the issue is about: "the register lists no
  such subject" is `:not_found`; "the register could not be read" is
  `{:registry_unavailable, reason}`.

  Replaces `entity_resolver_regression_test.exs`, which called the live site
  from unit tests and accepted any `{:ok, _}` or `{:error, _}` as a pass, and
  the previous content of this file, which had no test at all.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Prismatic.MA.EntityResolver
  alias Prismatic.OrJusticeFixtures, as: Fixtures

  describe "resolve/1 by IČO" do
    test "resolves 25725882 to REDACTED a.s. with the register's subjektId" do
      stub(&Fixtures.route/1)

      assert {:ok, ref} = EntityResolver.resolve(%{ico: "25725882"})

      assert ref == %{
               name: "REDACTED a.s.",
               ico: "25725882",
               confidence: 1.0,
               subjekt_id: "515574",
               struck_off: false
             }
    end

    test "resolves the SE and the s.r.o. fixtures" do
      stub(&Fixtures.route/1)

      assert {:ok, %{name: "REDACTED HOLDING, SE", subjekt_id: "329650"}} =
               EntityResolver.resolve(%{ico: "27927822"})

      assert {:ok, %{name: "Nový Opatov s.r.o.", subjekt_id: "1239464"}} =
               EntityResolver.resolve(%{ico: "21612455"})
    end

    test "a struck-off subject resolves and is flagged" do
      stub(&Fixtures.route/1)

      assert {:ok, %{name: "FH INVEST SE", struck_off: true}} =
               EntityResolver.resolve(%{ico: "28194306"})
    end

    test "the register's zero-hit answer is :not_found" do
      stub(&Fixtures.route/1)

      assert {:error, :not_found} = EntityResolver.resolve(%{ico: "00000019"})
    end

    test "a register that cannot be read is NOT :not_found" do
      for respond <- [
            fn conn -> Plug.Conn.send_resp(conn, 500, "") end,
            fn conn -> Plug.Conn.send_resp(conn, 404, "") end,
            fn conn -> Req.Test.transport_error(conn, :econnrefused) end,
            fn conn -> Req.Test.html(conn, "<html><body>maintenance</body></html>") end,
            fn conn ->
              Req.Test.html(conn, Fixtures.html("search_name_a_no_result_container.html"))
            end
          ] do
        stub(respond)

        assert {:error, {:registry_unavailable, _reason}} =
                 EntityResolver.resolve(%{ico: "25725882"})
      end
    end

    test "the reason the register was unreadable is carried" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 500, "") end)

      assert {:error, {:registry_unavailable, {:http_error, 500}}} =
               EntityResolver.resolve(%{ico: "25725882"})

      stub(fn conn -> Req.Test.html(conn, "<html></html>") end)

      assert {:error, {:registry_unavailable, {:unexpected_page, :no_result_container}}} =
               EntityResolver.resolve(%{ico: "25725882"})
    end

    test "a hit for a different IČO than the one asked is not accepted" do
      # The register answers the REDACTED page whatever was asked.
      stub(fn conn -> Req.Test.html(conn, Fixtures.html("search_ico_27927822.html")) end)

      assert {:error, {:registry_unavailable, {:ico_mismatch, ["27927822"]}}} =
               EntityResolver.resolve(%{ico: "25725882"})
    end

    test "input that is not an IČO is :invalid_ico" do
      stub(fn _conn -> flunk("no request expected") end)

      assert {:error, :invalid_ico} = EntityResolver.resolve(%{ico: "abc"})
    end
  end

  describe "resolve/1 by name" do
    test "an exact registered name resolves to its IČO and subjektId" do
      stub(&Fixtures.route/1)

      assert {:ok, ref} = EntityResolver.resolve(%{name: "REDACTED HOLDING, SE"})
      assert %{name: "REDACTED HOLDING, SE", ico: "27927822", subjekt_id: "329650"} = ref
      assert ref.confidence >= 0.7
    end

    test "a prefix shared by many subjects is :ambiguous, not a guess" do
      stub(&Fixtures.route/1)

      assert {:error, {:ambiguous, info}} = EntityResolver.resolve(%{name: "REDACTED"})

      # The register cut the list at "prvních 50", and the caller can see it.
      assert info.truncated
      assert info.total == 50
      assert length(info.candidates) == 10
      assert %{company_name: "REDACTED Zlíchov a.s.", ico: "26770067"} = hd(info.candidates)
    end

    test "the register's zero-hit answer is :not_found" do
      stub(&Fixtures.route/1)

      assert {:error, :not_found} = EntityResolver.resolve(%{name: "zzqxqzzneexistujexq"})
    end

    test "a refused query (bare form, HTTP 200) is NOT :not_found" do
      stub(&Fixtures.route/1)

      assert {:error, {:registry_unavailable, {:unexpected_page, :no_result_container}}} =
               EntityResolver.resolve(%{name: "a"})
    end

    test "an empty name is :invalid_name" do
      stub(fn _conn -> flunk("no request expected") end)

      assert {:error, :invalid_name} = EntityResolver.resolve(%{name: "  "})
    end
  end

  describe "resolve/1 by name: equally good candidates (regression)" do
    # The register is searched with jenPlatne=VSECHNY, so a struck-off and a
    # live subject of one name both come back and score the same. The first
    # row used to win.
    defp answer(rows) do
      stub(fn conn -> Req.Test.html(conn, Fixtures.same_name_page(rows)) end)
    end

    test "two live subjects with one name and different IČO are ambiguous, both listed" do
      answer([[ico: "11111111", subjekt_id: "1"], [ico: "22222222", subjekt_id: "2"]])

      assert {:error, {:ambiguous, info}} = EntityResolver.resolve(%{name: "REDACTED HOLDING, SE"})

      assert Enum.map(info.candidates, &{&1.company_name, &1.ico, &1.struck_off}) == [
               {"REDACTED HOLDING, SE", "11111111", false},
               {"REDACTED HOLDING, SE", "22222222", false}
             ]

      refute info.truncated
    end

    test "a live subject is preferred over a struck-off one of the same name, whatever the order" do
      for rows <- [
            [
              [ico: "11111111", subjekt_id: "1", struck_off: true],
              [ico: "22222222", subjekt_id: "2"]
            ],
            [
              [ico: "22222222", subjekt_id: "2"],
              [ico: "11111111", subjekt_id: "1", struck_off: true]
            ]
          ] do
        answer(rows)

        assert {:ok, %{ico: "22222222", subjekt_id: "2", struck_off: false}} =
                 EntityResolver.resolve(%{name: "REDACTED HOLDING, SE"})
      end
    end

    test "a struck-off and a live row of one IČO resolve to the live row, whatever the order" do
      for rows <- [
            [
              [ico: "11111111", subjekt_id: "1", struck_off: true],
              [ico: "11111111", subjekt_id: "2"]
            ],
            [
              [ico: "11111111", subjekt_id: "2"],
              [ico: "11111111", subjekt_id: "1", struck_off: true]
            ]
          ] do
        answer(rows)

        assert {:ok, %{ico: "11111111", subjekt_id: "2", struck_off: false}} =
                 EntityResolver.resolve(%{name: "REDACTED HOLDING, SE"})
      end
    end

    test "live is preferred only when that leaves exactly one" do
      answer([
        [ico: "11111111", subjekt_id: "1", struck_off: true],
        [ico: "22222222", subjekt_id: "2"],
        [ico: "33333333", subjekt_id: "3"]
      ])

      assert {:error, {:ambiguous, %{candidates: candidates}}} =
               EntityResolver.resolve(%{name: "REDACTED HOLDING, SE"})

      assert Enum.map(candidates, & &1.ico) == ["11111111", "22222222", "33333333"]
    end

    test "two struck-off subjects of one name are ambiguous" do
      answer([
        [ico: "11111111", subjekt_id: "1", struck_off: true],
        [ico: "22222222", subjekt_id: "2", struck_off: true]
      ])

      assert {:error, {:ambiguous, %{candidates: [%{struck_off: true}, %{struck_off: true}]}}} =
               EntityResolver.resolve(%{name: "REDACTED HOLDING, SE"})
    end

    test "a single match says whether the register cut its candidate list off" do
      stub(&Fixtures.route/1)

      assert {:ok, %{candidates_truncated: false}} =
               EntityResolver.resolve(%{name: "REDACTED HOLDING, SE"})
    end
  end
end
