# TACH:EXEMPT - Enforcement infrastructure test
defmodule Mix.Tasks.Check.Doctrines.PillarChangedModeTest do
  @moduledoc """
  End-to-end `--changed` behaviour through each pillar's public `check/2`.

  🇨🇿 Proč zvlášť od `HelpersChangedModeTest`: ten ověřuje aritmetiku pozic
  (`scannable_lines/2`, `only_changed_lines/3`) na úrovni primitiv. Tady jde o to,
  že jsou primitiva ve skutečnosti **zapojená** — pilíř může mít správné helpery
  a přesto si je drátovat špatně, a přesně ta chyba se tudy vrátí. Testy proto
  volají `check/2` proti reálnému staged diffu, ne interní funkce.

  Každý případ běží ve vlastním scratch repu s vlastním HEADem, takže se
  pracovní kopie vývojáře nedotkne a `git diff --cached` má definovanou základnu.
  """
  use ExUnit.Case, async: false

  alias Mix.Tasks.Check.Doctrines.Perf
  alias Mix.Tasks.Check.Doctrines.Seal
  alias Mix.Tasks.Check.Doctrines.Zero

  @moduletag :unit

  # The pillars only look at files under a `lib/` path, and skip anything whose
  # path matches an exclusion segment — `check/doctrines/` among them, which is
  # why the fixture does not live under a name resembling this test's own path.
  @rel "apps/fixture/lib/fixture/probe.ex"

  setup do
    previous = System.get_env("GIT_INDEX_FILE")
    System.delete_env("GIT_INDEX_FILE")

    repo = Path.join(System.tmp_dir!(), "pillar_repo_#{:erlang.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(repo, Path.dirname(@rel)))

    on_exit(fn ->
      File.rm_rf!(repo)

      if previous,
        do: System.put_env("GIT_INDEX_FILE", previous),
        else: System.delete_env("GIT_INDEX_FILE")
    end)

    {_, 0} = System.cmd("git", ["init", "-q", "-b", "main", repo], stderr_to_stdout: true)

    {:ok, repo: repo}
  end

  defp git(repo, args) do
    config = [
      "-C",
      repo,
      "-c",
      "user.email=test@example.invalid",
      "-c",
      "user.name=doctrine-test",
      "-c",
      "commit.gpgsign=false",
      "-c",
      "core.hooksPath=/dev/null"
    ]

    System.cmd("git", config ++ args, stderr_to_stdout: true, env: [{"GIT_INDEX_FILE", nil}])
  end

  # Commits `base`, then stages `updated`, so only the difference is "changed".
  defp commit_then_stage(repo, base, updated) do
    path = Path.join(repo, @rel)

    File.write!(path, base)
    {_, 0} = git(repo, ["add", "--", @rel])
    {_, 0} = git(repo, ["commit", "-m", "base"])

    File.write!(path, updated)
    {_, 0} = git(repo, ["add", "--", @rel])
    :ok
  end

  defp check(repo, module), do: File.cd!(repo, fn -> module.check([@rel], changed: true) end)

  defp violations(:ok), do: []
  defp violations({:violations, list}), do: list

  describe "ZERO in changed mode" do
    test "reports a newly added bare rescue at its real line", %{repo: repo} do
      base = """
      defmodule Fixture.Probe do
        def untouched, do: :ok
      end
      """

      updated = """
      defmodule Fixture.Probe do
        def untouched, do: :ok

        def risky do
          do_work()
        rescue
          _ -> :ok
        end
      end
      """

      commit_then_stage(repo, base, updated)

      found = repo |> check(Zero) |> violations()

      assert found != [], "a bare rescue added by this commit must be reported"

      # The reported position must be the line in the file, not an offset into
      # the added-line stream. `rescue` sits on line 6 of the updated file.
      assert Enum.any?(found, fn v -> v.line == 6 end),
             "expected a violation at line 6, got: #{inspect(Enum.map(found, & &1.line))}"
    end

    test "leaves a pre-existing bare rescue in untouched code alone", %{repo: repo} do
      base = """
      defmodule Fixture.Probe do
        def risky do
          do_work()
        rescue
          _ -> :ok
        end
      end
      """

      # The rescue is old; only a harmless function is added.
      updated = """
      defmodule Fixture.Probe do
        def risky do
          do_work()
        rescue
          _ -> :ok
        end

        def added, do: :fine
      end
      """

      commit_then_stage(repo, base, updated)

      assert check(repo, Zero) == :ok,
             "changed mode must not charge this commit for code it did not touch"
    end

    test "a typed rescue whose clause is on the next line is not a violation", %{repo: repo} do
      # The historical false positive: the regex sees a bare `rescue` token and
      # the clause type lives on the following line. Reading that neighbouring
      # line only works while numbering stays absolute.
      base = """
      defmodule Fixture.Probe do
        def untouched, do: :ok
      end
      """

      updated = """
      defmodule Fixture.Probe do
        def untouched, do: :ok

        def typed do
          do_work()
        rescue
          e in RuntimeError -> {:error, e}
        end
      end
      """

      commit_then_stage(repo, base, updated)

      found = repo |> check(Zero) |> violations()

      refute Enum.any?(found, fn v -> v.check == "BARE_RESCUE" end),
             "typed rescue misreported as bare: #{inspect(found)}"
    end
  end

  describe "SEAL in changed mode" do
    test "reports an added injection sink and ignores the untouched one", %{repo: repo} do
      base = """
      defmodule Fixture.Probe do
        def old(id), do: Repo.query("SELECT * FROM t WHERE id = \#{id}")
      end
      """

      updated = """
      defmodule Fixture.Probe do
        def old(id), do: Repo.query("SELECT * FROM t WHERE id = \#{id}")
        def added(id), do: Repo.query("SELECT * FROM u WHERE id = \#{id}")
      end
      """

      commit_then_stage(repo, base, updated)

      found = repo |> check(Seal) |> violations()

      assert Enum.map(found, & &1.line) == [3],
             "only the added sink is this commit's, and it sits on line 3: #{inspect(found)}"
    end

    test "an inline marker on the added line suppresses it", %{repo: repo} do
      # Marker scoping resolves against real line numbers; under the old
      # renumbering it landed on an unrelated line and failed to suppress.
      base = """
      defmodule Fixture.Probe do
        def untouched, do: :ok
      end
      """

      updated = """
      defmodule Fixture.Probe do
        def untouched, do: :ok
        # SEAL:RAW_SQL_OK
        def added(id), do: Repo.query("SELECT * FROM u WHERE id = \#{id}")
      end
      """

      commit_then_stage(repo, base, updated)

      found = repo |> check(Seal) |> violations()

      refute Enum.any?(found, fn v -> v.check == "SQL_INJECTION" end),
             "marker on the neighbouring line must suppress the finding: #{inspect(found)}"
    end
  end

  describe "PERF in changed mode" do
    test "reports an added unbounded query and ignores the untouched one", %{repo: repo} do
      base = """
      defmodule Fixture.Probe do
        def old, do: Repo.all(Thing)
      end
      """

      updated = """
      defmodule Fixture.Probe do
        def old, do: Repo.all(Thing)
        def added, do: Repo.all(Other)
      end
      """

      commit_then_stage(repo, base, updated)

      found = repo |> check(Perf) |> violations()

      assert found != [], "an unbounded query added by this commit must be reported"

      assert Enum.all?(found, fn v -> v.line == 3 end),
             "only the added line is this commit's: #{inspect(Enum.map(found, & &1.line))}"
    end

    test "keeps the surrounding context needed to judge an added line", %{repo: repo} do
      # The point of scanning the whole source: this Repo call is only an N+1
      # because of the `Enum.map` wrapping it, and that wrapper is NOT part of
      # the diff. Narrowing the input would hide the enclosing call and the
      # violation with it.
      base = """
      defmodule Fixture.Probe do
        def load(ids) do
          Enum.map(ids, fn id ->
            id
          end)
        end
      end
      """

      updated = """
      defmodule Fixture.Probe do
        def load(ids) do
          Enum.map(ids, fn id ->
            Repo.get(Thing, id)
          end)
        end
      end
      """

      commit_then_stage(repo, base, updated)

      found = repo |> check(Perf) |> violations()

      assert Enum.any?(found, fn v -> v.line == 4 end),
             "the added Repo call inside the untouched Enum.map must still be seen: " <>
               inspect(found)
    end
  end
end
