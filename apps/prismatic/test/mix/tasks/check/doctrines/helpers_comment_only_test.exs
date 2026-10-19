# TACH:EXEMPT - Enforcement infrastructure test
defmodule Mix.Tasks.Check.Doctrines.HelpersCommentOnlyTest do
  @moduledoc """
  No staged change is exempt from the doctrine pillars (#2055, option a).

  Ten pillars (DOCS, M5M, NMND, NMSC, NWB, OTEL, PERF, SEAL, TACH, ZERO) used to
  skip a file when `Helpers.comment_only_changes?/2` said its staged change was
  comment-only. The classifier never matched a real comment edit, and every
  `true` it returned was a change those pillars should have checked: binary
  modifications, mode-only changes and empty added files. The exemption and its
  helpers are gone. This file keeps its name: it used to pin the classifier, and
  now pins that there is none. Two properties of the removal are guarded:

  * **No skip path.** Each of the ten pillars reports a planted violation even
    when the caller hands it the old `comment_only:` set naming the file. Before
    the removal every one of them answered `:ok` here.
  * **No per-file git process.** A full scan through the same ten pillars
    spawns no `git diff --cached` and no `git ls-files --error-unmatch`. The
    per-file probe cost 2 git processes per file per pillar (~138k on a full
    scan, the 2026-08-30 CI timeout); without the precomputed set it would come
    straight back if a skip were reintroduced the naive way.

  The consumer side (a comment-only edit, a binary change and a mode-only change
  each failing `mix check.doctrines --changed`) is in
  pillar_changed_mode_test.exs, which owns the scratch-repository harness.

  Why `async: false`: the tests change the VM-wide cwd (`File.cd!/2`) and the
  spawn counter prepends a PATH wrapper for the whole VM.
  """
  use ExUnit.Case, async: false

  alias Mix.Tasks.Check.Doctrines.Docs
  alias Mix.Tasks.Check.Doctrines.M5m
  alias Mix.Tasks.Check.Doctrines.Nmnd
  alias Mix.Tasks.Check.Doctrines.Nmsc
  alias Mix.Tasks.Check.Doctrines.Nwb
  alias Mix.Tasks.Check.Doctrines.Otel
  alias Mix.Tasks.Check.Doctrines.Perf
  alias Mix.Tasks.Check.Doctrines.Seal
  alias Mix.Tasks.Check.Doctrines.Tach
  alias Mix.Tasks.Check.Doctrines.Zero

  @moduletag :unit

  # The pillars only look at `.ex` files under a `lib/` path and skip any path
  # with an excluded segment (`check/doctrines/` among them), so the fixtures
  # live under a neutral app path relative to a scratch cwd.
  @lib "apps/fixture/lib/fixture"

  # One planted violation per pillar. TACH needs no source of its own: the scratch
  # tree has no test file for its fixture, so MISSING_TEST fires.
  @docs_source """
  defmodule Fixture.DocsProbe do
    def untouched, do: :ok
  end
  """

  @m5m_source """
  defmodule Fixture.M5mProbe do
    @moduledoc false
    def wait, do: Process.sleep(600_000)
  end
  """

  @nmnd_source """
  defmodule Fixture.NmndProbe do
    @moduledoc false
    def run, do: raise "not implemented"
  end
  """

  @nmsc_source """
  defmodule Fixture.NmscProbe do
    @moduledoc false
    use GenServer
    def build, do: System.cmd("mix", ["compile"])
  end
  """

  @nwb_source """
  defmodule Fixture.NwbProbe do
    @moduledoc false
    # workaround until the upstream fix ships
    def run, do: :ok
  end
  """

  @otel_source """
  defmodule Fixture.OtelProbe do
    @moduledoc false
    use GenServer
  end
  """

  @perf_source """
  defmodule Fixture.PerfProbe do
    @moduledoc false
    def everything, do: Repo.all(Thing)
  end
  """

  @seal_source """
  defmodule Fixture.SealProbe do
    @moduledoc false
    def by_id(id), do: Repo.query("SELECT * FROM u WHERE id = \#{id}")
  end
  """

  @tach_source """
  defmodule Fixture.TachProbe do
    @moduledoc false
    def run, do: :ok
  end
  """

  @zero_source """
  defmodule Fixture.ZeroProbe do
    @moduledoc false
    def risky do
      do_work()
    rescue
      _ -> :ok
    end
  end
  """

  # {pillar module, fixture file name, source, the check id the pillar must report}
  @fixtures [
    {Docs, "docs_probe.ex", @docs_source, "MISSING_MODULEDOC"},
    {M5m, "m5m_probe.ex", @m5m_source, "LONG_SLEEP"},
    {Nmnd, "nmnd_probe.ex", @nmnd_source, "NOT_IMPLEMENTED"},
    {Nmsc, "nmsc_probe.ex", @nmsc_source, "AUTO_STARTUP_MIX_SPAWN"},
    {Nwb, "nwb_probe.ex", @nwb_source, "TEMP_WORKAROUND"},
    {Otel, "otel_probe.ex", @otel_source, "GENSERVER_NO_TELEMETRY"},
    {Perf, "perf_probe.ex", @perf_source, "UNBOUNDED_QUERY"},
    {Seal, "seal_probe.ex", @seal_source, "SQL_INJECTION"},
    {Tach, "tach_probe.ex", @tach_source, "MISSING_TEST"},
    {Zero, "zero_probe.ex", @zero_source, "BARE_RESCUE"}
  ]

  setup do
    dir = Path.join(System.tmp_dir!(), "no_exemption_#{:erlang.unique_integer([:positive])}")
    File.mkdir_p!(Path.join(dir, @lib))
    on_exit(fn -> File.rm_rf!(dir) end)

    for {_module, name, source, _check} <- @fixtures do
      File.write!(Path.join([dir, @lib, name]), source)
    end

    {:ok, dir: dir}
  end

  defp rel(name), do: Path.join(@lib, name)

  defp checks_reported(:ok), do: []
  defp checks_reported({:violations, list}), do: Enum.map(list, & &1.check)

  # PATH wrapper that records every git subprocess spawned while `fun` runs.
  defp count_git_spawns(fun) do
    real_git = System.find_executable("git")

    dir = Path.join(System.tmp_dir!(), "gitcount_exempt_#{:erlang.unique_integer([:positive])}")
    log = Path.join(dir, "calls.log")
    File.mkdir_p!(dir)
    File.write!(log, "")

    File.write!(Path.join(dir, "git"), """
    #!/bin/sh
    echo "$@" >> "#{log}"
    exec "#{real_git}" "$@"
    """)

    File.chmod!(Path.join(dir, "git"), 0o755)

    previous_path = System.get_env("PATH")
    System.put_env("PATH", dir <> ":" <> previous_path)

    try do
      result = fun.()
      spawns = log |> File.read!() |> String.split("\n", trim: true)
      {result, spawns}
    after
      System.put_env("PATH", previous_path)
      File.rm_rf!(dir)
    end
  end

  describe "no pillar has a skip path for a staged change" do
    for {module, name, _source, check} <- @fixtures do
      @pillar module
      @fixture_name name
      @expected_check check

      test "#{inspect(module)} reports #{check} despite a comment-only claim", %{dir: dir} do
        file = rel(@fixture_name)

        # The exact opts shape check.doctrines used to pass every pillar. Before
        # #2055 the pillar consulted this set and skipped the file (`:ok`).
        opts = [comment_only: MapSet.new([file])]

        result = File.cd!(dir, fn -> @pillar.check([file], opts) end)
        reported = checks_reported(result)

        assert @expected_check in reported,
               "#{inspect(@pillar)} must check #{file} and report #{@expected_check}, got: " <>
                 inspect(reported)
      end
    end
  end

  describe "full-scan subprocess bound" do
    test "the ten pillars spawn no per-file git process across files × pillars", %{dir: dir} do
      # 10 planted fixtures plus 40 copies of the DOCS one: 50 files × 10 pillars.
      # The scratch cwd is not a repository, so the removed probe's
      # `ls-files --error-unmatch` failed and it stopped there: 1 spawn per file
      # per pillar, 500 here (2 per file per pillar for a tracked file).
      copies =
        for i <- 1..40 do
          name = "docs_copy_#{i}.ex"
          File.write!(Path.join([dir, @lib, name]), @docs_source)
          rel(name)
        end

      files = Enum.map(@fixtures, fn {_m, name, _s, _c} -> rel(name) end) ++ copies
      modules = Enum.map(@fixtures, fn {module, _n, _s, _c} -> module end)

      {results, spawns} =
        count_git_spawns(fn ->
          results = File.cd!(dir, fn -> Enum.map(modules, & &1.check(files, [])) end)
          # Positive control: a git call made inside the window must be logged,
          # so an empty log means "no spawn", not "the wrapper saw nothing".
          {_out, 0} = System.cmd("git", ["--version"])
          results
        end)

      assert "--version" in spawns, "PATH wrapper intercepted nothing: #{inspect(spawns)}"

      # The scan really ran: every pillar judged the files and found something.
      assert Enum.all?(results, &match?({:violations, [_ | _]}, &1)), inspect(results)

      # Only the signatures of a per-file staged-diff probe are matched: the
      # umbrella application boots during tests and may spawn unrelated git
      # processes inside the measured window.
      assert Enum.filter(spawns, &String.contains?(&1, "diff --cached")) == []
      assert Enum.filter(spawns, &String.contains?(&1, "ls-files --error-unmatch")) == []
    end
  end
end
