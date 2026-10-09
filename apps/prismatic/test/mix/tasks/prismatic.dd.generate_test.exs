defmodule Mix.Tasks.Prismatic.Dd.GenerateTest do
  @moduledoc """
  Regression tests for `mix prismatic.dd.generate` (GitLab #2093).

  `--ico 25725882` printed "Company not found in Czech registries" for a
  company that exists, because the register could not be parsed. The task now
  says which of two things happened: the register answered and lists no such
  subject, or the register could not be read.

  No socket is opened: the register is a `Req.Test` stub serving captured
  pages. Replaces `prismatic_dd_generate_regression_test.exs`, which ran the
  task against the live site (where its failure path called `System.halt/1`)
  and otherwise asserted only that the module was loaded.
  """
  use Prismatic.Registries.OfflineCase, async: false

  alias Mix.Tasks.Prismatic.Dd.Generate
  alias Prismatic.OrJusticeFixtures, as: Fixtures

  setup do
    previous_shell = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(previous_shell) end)
    :ok
  end

  describe "entity resolution outcome" do
    test "a company the register lists resolves (it used to read as not found)" do
      stub(&Fixtures.route/1)

      assert {:ok, %{name: "REDACTED a.s."}} =
               Prismatic.MA.EntityResolver.resolve(%{ico: "25725882"})
    end

    test "a confirmed empty answer says the register lists no such subject" do
      stub(&Fixtures.route/1)

      error = assert_raise Mix.Error, fn -> Generate.run(["--ico", "00000019"]) end

      assert error.message =~ "Not registered"
      assert error.message =~ "answered and lists no subject for IČO 00000019"
      refute error.message =~ "Could not read"
    end

    test "an unreadable register says so and is not reported as \"not registered\"" do
      stub(fn conn -> Plug.Conn.send_resp(conn, 500, "") end)

      error = assert_raise Mix.Error, fn -> Generate.run(["--ico", "25725882"]) end

      assert error.message =~
               "Could not read the public register (or.justice.cz) for IČO 25725882"

      assert error.message =~ "{:http_error, 500}"
      assert error.message =~ ~s|This is NOT a "not registered" result|
      refute error.message =~ "lists no subject"
    end

    test "an unexpected page (HTTP 200) is reported as unreadable too" do
      stub(fn conn -> Req.Test.html(conn, "<html><body>maintenance</body></html>") end)

      error = assert_raise Mix.Error, fn -> Generate.run(["--subject", "REDACTED a.s."]) end

      assert error.message =~
               ~s|Could not read the public register (or.justice.cz) for "REDACTED a.s."|

      assert error.message =~ ":no_result_container"
    end

    test "an ambiguous name lists the candidates and asks for an IČO" do
      stub(&Fixtures.route/1)

      error = assert_raise Mix.Error, fn -> Generate.run(["--subject", "REDACTED"]) end

      assert error.message =~ "No single match: the register returned 50 candidate(s)"
      assert error.message =~ "- REDACTED Zlíchov a.s. (IČO 26770067)"
      assert error.message =~ "… and 40 more"
      assert error.message =~ "The register cut its list off"
      assert error.message =~ "Use --ico"
    end

    test "two subjects with one name are listed with their state" do
      stub(fn conn ->
        Req.Test.html(
          conn,
          Fixtures.same_name_page([
            [ico: "11111111", subjekt_id: "1", struck_off: true],
            [ico: "22222222", subjekt_id: "2", struck_off: true]
          ])
        )
      end)

      error = assert_raise Mix.Error, fn -> Generate.run(["--subject", "REDACTED HOLDING, SE"]) end

      assert error.message =~ "- REDACTED HOLDING, SE (IČO 11111111, struck off)"
      assert error.message =~ "- REDACTED HOLDING, SE (IČO 22222222, struck off)"
    end
  end

  describe "resolution_failure/2" do
    test "the two outcomes have different wording" do
      not_found = Generate.resolution_failure(:not_found, %{ico: "1"})
      unreadable = Generate.resolution_failure({:registry_unavailable, :timeout}, %{ico: "1"})

      assert not_found =~ "Not registered"
      assert unreadable =~ "Could not read"
      refute unreadable =~ "Not registered:"
      refute not_found == unreadable
    end

    test "invalid input is named" do
      assert Generate.resolution_failure(:invalid_ico, %{ico: "abc"}) =~
               "IČO abc is not a valid IČO"

      assert Generate.resolution_failure(:invalid_name, %{name: ""}) =~ "name is empty"
    end
  end

  describe "arguments" do
    test "no --subject and no --ico is a usage error, not a halt" do
      stub(fn _conn -> flunk("no request expected") end)

      error = assert_raise Mix.Error, fn -> Generate.run([]) end

      assert error.message =~ "Must provide --subject or --ico"
      assert error.message =~ "Usage: mix prismatic.dd.generate"
    end

    test "an unknown switch is a usage error (--output used to be dropped silently)" do
      stub(fn _conn -> flunk("no request expected") end)

      error =
        assert_raise Mix.Error, fn ->
          Generate.run(["--ico", "25725882", "--output", "/tmp/x"])
        end

      assert error.message =~ "Unknown or malformed option: --output"
      assert error.message =~ "Usage: mix prismatic.dd.generate"

      assert {:error, "Unknown or malformed option: --frobnicate"} =
               Generate.parse_args(["--ico", "1", "--frobnicate"])
    end

    test "--subject and --ico together are refused (--subject used to win silently)" do
      assert {:error, "Give either --subject or --ico, not both"} =
               Generate.parse_args(["--subject", "REDACTED a.s.", "--ico", "25725882"])
    end

    test "a stray positional argument is refused" do
      assert {:error, "Unexpected argument: REDACTED a.s." <> _} =
               Generate.parse_args(["--subject", "Na", "REDACTED", "a.s."])
    end

    test "valid arguments parse into the subject and options" do
      assert {:ok, %{ico: "25725882"}, %{out: "/tmp/dd", pdf: false, verbose: false}} =
               Generate.parse_args(["--ico", "25725882", "--out", "/tmp/dd"])

      assert {:ok, %{name: "REDACTED a.s."}, %{out: "reports", pdf: true}} =
               Generate.parse_args(["--subject", "REDACTED a.s.", "--pdf"])
    end
  end
end
