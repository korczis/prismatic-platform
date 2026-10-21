defmodule Doctrine.InertTestFilesTest do
  @moduledoc """
  Guard for issue #1933 (child c1): stop the inert `*_test.ex` debt from growing.

  ExUnit loads only `*_test.exs`, and `elixirc_paths(:test)` is `["lib", "test/support"]`
  (see `apps/prismatic/mix.exs`), so a file matching `apps/*/test/**/*_test.ex` outside any
  `/test/support/` path is neither compiled nor run. Its assertions are dead code that reads
  as coverage.

  Every inert file that existed when the guard landed is listed in
  `test/doctrine/inert_test_files/<app>.txt`: one path per line, relative to
  `apps/<app>/test/`, sorted and unique.
  The lists may only shrink:

    * an inert file that is not on its app's list fails (rename it to `.exs`);
    * a listed path that is no longer an inert `*_test.ex` fails (delete the line);
    * an app with inert files needs a list, and a list for an app with none fails
      (delete the emptied file).

  The activation batches of #1933 (c2-c10) each empty only their own app's list, so they
  never conflict with each other.
  """

  use ExUnit.Case, async: true

  # This file lives at apps/prismatic/test/doctrine/. Walk four dirs up to
  # reach the umbrella root regardless of where ExUnit's CWD points.
  @umbrella_root Path.expand("../../../..", __DIR__)
  @baseline_dir "apps/prismatic/test/doctrine/inert_test_files"

  @type finding ::
          {:unlisted, String.t()}
          | {:stale, String.t(), String.t()}
          | {:missing_baseline, String.t()}
          | {:obsolete_baseline, String.t()}
          | {:unsorted_baseline, String.t()}

  test "no inert *_test.ex beyond the shrink-only per-app baselines" do
    # Positive control: from a wrong root both globs match nothing and `findings/1`
    # returns [], so the guard would pass without having checked anything.
    assert umbrella_root?(@umbrella_root),
           "#{@umbrella_root} is not the umbrella root; fix the relative path in @umbrella_root"

    findings = findings(@umbrella_root)

    assert findings == [],
           """
           Inert test file guard (#1933) failed:
             #{Enum.map_join(findings, "\n  ", &format_finding/1)}
           """
  end

  describe "findings/1 against a fixture tree" do
    setup do
      name = "inert_test_files_#{System.unique_integer([:positive])}"
      root = Path.join(System.tmp_dir!(), name)
      on_exit(fn -> File.rm_rf!(root) end)

      put(root, "apps/foo/test/a_test.ex")
      put(root, "apps/foo/test/active_test.exs")
      put_baseline(root, "foo", ["a_test.ex"])

      %{root: root}
    end

    test "a clean tree has no findings", %{root: root} do
      assert findings(root) == []
    end

    test "a new unlisted *_test.ex is reported", %{root: root} do
      put(root, "apps/foo/test/nested/new_test.ex")

      new_file = "apps/foo/test/nested/new_test.ex"

      assert findings(root) == [{:unlisted, new_file}]
      assert format_finding({:unlisted, new_file}) =~ new_file
      assert format_finding({:unlisted, new_file}) =~ "rename it to .exs"
    end

    test "a listed file renamed to .exs is reported as a stale entry", %{root: root} do
      put(root, "apps/foo/test/b_test.exs")
      put_baseline(root, "foo", ["a_test.ex", "b_test.ex"])

      assert findings(root) == [{:stale, "foo", "b_test.ex"}]
    end

    test "a *_test.ex under test/support is ignored", %{root: root} do
      put(root, "apps/foo/test/support/fixture_test.ex")
      put(root, "apps/bar/test/support/helpers/other_test.ex")

      assert findings(root) == []
    end

    test "an app with inert files but no baseline is reported", %{root: root} do
      put(root, "apps/baz/test/x_test.ex")

      assert findings(root) == [
               {:missing_baseline, "baz"},
               {:unlisted, "apps/baz/test/x_test.ex"}
             ]
    end

    test "a baseline for an app without inert files is reported", %{root: root} do
      put_baseline(root, "bar", [])

      assert findings(root) == [{:obsolete_baseline, "bar"}]
    end

    test "an entry that leaves its app's test dir is stale and its file unlisted", %{
      root: root
    } do
      put(root, "apps/bar/test/y_test.ex")
      put_baseline(root, "foo", ["../../bar/test/y_test.ex", "a_test.ex"])

      assert findings(root) == [
               {:missing_baseline, "bar"},
               {:unlisted, "apps/bar/test/y_test.ex"},
               {:stale, "foo", "../../bar/test/y_test.ex"}
             ]
    end

    test "only a directory with mix.exs and apps/prismatic counts as the root", %{root: root} do
      refute umbrella_root?(root)

      put(root, "mix.exs")
      put(root, "apps/prismatic/mix.exs")

      assert umbrella_root?(root)
      refute umbrella_root?(Path.join(root, "apps"))
      refute umbrella_root?(Path.join(root, "missing"))
    end

    test "an unsorted or duplicated baseline is reported", %{root: root} do
      put(root, "apps/foo/test/b_test.ex")
      put_baseline(root, "foo", ["b_test.ex", "a_test.ex"])

      assert findings(root) == [{:unsorted_baseline, "foo"}]

      put_baseline(root, "foo", ["a_test.ex", "a_test.ex", "b_test.ex"])

      assert findings(root) == [{:unsorted_baseline, "foo"}]
    end
  end

  # Compares the inert files on disk under `root` with the baselines under `root`.
  # Returns the findings in term order (2-tuples before 3-tuples); `[]` means the tree
  # matches its baselines.
  @spec findings(Path.t()) :: [finding()]
  defp findings(root) do
    inert = inert_files(root)
    baselines = read_baselines(root)
    inert_apps = inert |> Enum.map(&app_of/1) |> MapSet.new()

    listed =
      Map.new(baselines, fn {app, entries} ->
        {app, MapSet.new(entries, &Path.join(["apps", app, "test", &1]))}
      end)

    missing =
      for app <- inert_apps, not Map.has_key?(baselines, app), do: {:missing_baseline, app}

    unlisted =
      for path <- inert,
          path not in Map.get(listed, app_of(path), MapSet.new()),
          do: {:unlisted, path}

    per_baseline =
      Enum.flat_map(baselines, fn {app, entries} ->
        obsolete = if app in inert_apps, do: [], else: [{:obsolete_baseline, app}]
        in_order = entries == entries |> Enum.sort() |> Enum.uniq()
        unsorted = if in_order, do: [], else: [{:unsorted_baseline, app}]

        stale =
          for entry <- entries,
              Path.join(["apps", app, "test", entry]) not in inert,
              do: {:stale, app, entry}

        obsolete ++ unsorted ++ stale
      end)

    Enum.sort(missing ++ unlisted ++ per_baseline)
  end

  # The umbrella root holds the umbrella mix.exs and the apps/prismatic app (this file's).
  defp umbrella_root?(root) do
    File.regular?(Path.join(root, "mix.exs")) and File.dir?(Path.join(root, "apps/prismatic"))
  end

  defp inert_files(root) do
    root
    |> Path.join("apps/*/test/**/*_test.ex")
    |> Path.wildcard()
    |> Enum.map(&Path.relative_to(&1, root))
    |> Enum.reject(&String.contains?(&1, "/test/support/"))
    |> MapSet.new()
  end

  defp read_baselines(root) do
    root
    |> Path.join(@baseline_dir)
    |> Path.join("*.txt")
    |> Path.wildcard()
    |> Map.new(fn file ->
      entries = file |> File.read!() |> String.split("\n", trim: true)
      {Path.basename(file, ".txt"), entries}
    end)
  end

  defp app_of(path) do
    case Path.split(path) do
      ["apps", app | _] -> app
      _ -> nil
    end
  end

  defp format_finding({:unlisted, path}),
    do: "#{path}: new inert test file; ExUnit only loads *_test.exs, rename it to .exs"

  defp format_finding({:stale, app, path}),
    do: "#{@baseline_dir}/#{app}.txt: #{path} is not an inert apps/#{app}/test file; delete it"

  defp format_finding({:missing_baseline, app}),
    do: "apps/#{app} has inert *_test.ex files but no baseline; rename them to .exs"

  defp format_finding({:obsolete_baseline, app}),
    do: "apps/#{app} has no inert *_test.ex left; delete #{@baseline_dir}/#{app}.txt"

  defp format_finding({:unsorted_baseline, app}),
    do: "#{@baseline_dir}/#{app}.txt must be sorted and unique (LC_ALL=C sort -u)"

  defp put(root, rel) do
    path = Path.join(root, rel)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, "")
  end

  defp put_baseline(root, app, entries) do
    path = Path.join([root, @baseline_dir, "#{app}.txt"])
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, Enum.map_join(entries, &(&1 <> "\n")))
  end
end
