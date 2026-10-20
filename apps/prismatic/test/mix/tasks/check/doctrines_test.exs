defmodule Mix.Tasks.Check.DoctrinesTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines.Deps
  alias Mix.Tasks.Check.Doctrines.Docs
  alias Mix.Tasks.Check.Doctrines.Fllm
  alias Mix.Tasks.Check.Doctrines.Gitl
  alias Mix.Tasks.Check.Doctrines.Helpers
  alias Mix.Tasks.Check.Doctrines.Know
  alias Mix.Tasks.Check.Doctrines.M5m
  alias Mix.Tasks.Check.Doctrines.Nclb
  alias Mix.Tasks.Check.Doctrines.Nllb
  alias Mix.Tasks.Check.Doctrines.Nmnd
  alias Mix.Tasks.Check.Doctrines.Nwb
  alias Mix.Tasks.Check.Doctrines.Otel
  alias Mix.Tasks.Check.Doctrines.Perf
  alias Mix.Tasks.Check.Doctrines.Rdme
  alias Mix.Tasks.Check.Doctrines.Seal
  alias Mix.Tasks.Check.Doctrines.Tach
  alias Mix.Tasks.Check.Doctrines.Zero

  # apps/prismatic, resolved from this file rather than from the cwd. `mix test`
  # runs with the app directory as cwd, the umbrella root runs it from the root,
  # and a cwd-relative "apps/prismatic" exists only in the second (#2118).
  @app_dir Path.expand("../../../..", __DIR__)

  # ============================================================
  # Helpers Tests
  # ============================================================

  describe "Helpers" do
    test "lib_files_only filters correctly" do
      files = ["apps/foo/lib/bar.ex", "apps/foo/test/bar_test.exs", "config/dev.exs", "mix.exs"]
      assert Helpers.lib_files_only(files) == ["apps/foo/lib/bar.ex"]
    end

    test "lib_files_only keeps umbrella-root lib files and still drops excluded ones" do
      # #2050: a root path begins "lib/" with no leading slash, so the old
      # contains?("/lib/") test dropped every root-lib file. Both outcomes of the
      # new starts_with branch are pinned: a root task is kept, while the doctrine
      # checker (excluded by segment) and a root non-lib path are not.
      files = [
        "lib/mix/tasks/foo.ex",
        "apps/prismatic/lib/mix/tasks/check/doctrines/x.ex",
        "libx/foo.ex",
        "lib/mix/tasks/foo.exs"
      ]

      assert Helpers.lib_files_only(files) == ["lib/mix/tasks/foo.ex"]
    end

    test "lib_files_only keeps the enforcement subsystem" do
      # #2050: `enforcement/` used to be an excluded segment.
      path = "apps/prismatic/lib/prismatic/enforcement/hot_reload_coordinator.ex"
      assert Helpers.lib_files_only([path]) == [path]
      refute Helpers.excluded?(path)
    end

    test "excluded? detects excluded paths" do
      assert Helpers.excluded?("apps/foo/_build/lib/bar.ex")
      assert Helpers.excluded?("deps/phoenix/lib/phoenix.ex")
      refute Helpers.excluded?("apps/foo/lib/bar.ex")
    end

    test "exempt? detects pillar markers" do
      content = "# ZERO:EXEMPT\ndefmodule Foo do\nend"
      assert Helpers.exempt?(content, "test.ex", :zero)
      refute Helpers.exempt?(content, "test.ex", :perf)
    end

    test "has_marker? detects specific markers" do
      content = "# ZERO:BARE_RESCUE_OK\nrescue _ -> :ok"
      assert Helpers.has_marker?(content, "# ZERO:BARE_RESCUE_OK")
      refute Helpers.has_marker?(content, "# ZERO:TO_ATOM_OK")
    end

    test "scan_lines finds pattern matches with line numbers" do
      content = "line one\nString.to_atom(x)\nline three"
      matches = Helpers.scan_lines(content, ~r/String\.to_atom/)
      assert [{2, "String.to_atom(x)"}] = matches
    end

    test "violation creates proper struct" do
      v = Helpers.violation("file.ex", "CHECK", "message", :zero, 42)
      assert v.file == "file.ex"
      assert v.check == "CHECK"
      assert v.message == "message"
      assert v.pillar == :zero
      assert v.line == 42
    end

    test "to_result returns :ok for empty list" do
      assert Helpers.to_result([]) == :ok
    end

    test "to_result wraps non-empty list" do
      violations = [Helpers.violation("f", "C", "m", :zero)]
      assert {:violations, ^violations} = Helpers.to_result(violations)
    end

    test "app_dirs discovers umbrella apps" do
      # app_dirs uses relative paths, so works from project root
      # In umbrella tests, Mix.Project.deps_paths gives us the root
      root =
        Mix.Project.deps_paths()
        |> Map.values()
        |> List.first()
        |> Path.dirname()
        |> Path.dirname()

      dirs = Path.wildcard(Path.join(root, "apps/*/mix.exs")) |> Enum.map(&Path.dirname/1)

      assert is_list(dirs)
      # Platform currently has 92 umbrella apps (mix prismatic.stats.validate
      # is the dynamic source of truth). Use a generous lower bound that
      # tolerates app additions and removals without forcing test churn.
      assert length(dirs) > 50
    end

    test "discover_modules finds defmodule names" do
      # The path used to be the cwd-relative "apps/prismatic", which under
      # app-level `mix test` globbed apps/prismatic/apps/prismatic/lib and found
      # nothing. Both assertions name modules that live in this app's lib tree.
      assert File.regular?(Path.join(@app_dir, "mix.exs"))

      modules = Helpers.discover_modules(@app_dir)
      assert "Mix.Tasks.Check.Doctrines.Helpers" in modules
      assert "Prismatic.NCLB.Inventory.Pillars" in modules
    end
  end

  # ============================================================
  # ZERO Pillar Tests
  # ============================================================

  describe "Zero pillar" do
    test "detects String.to_atom" do
      file =
        create_temp_file("""
        defmodule Foo do
          def bar(x), do: String.to_atom(x)
        end
        """)

      assert {:violations, violations} = Zero.check([file], [])
      assert Enum.any?(violations, &(&1.check == "STRING_TO_ATOM"))
    after
      cleanup_temp_files()
    end

    test "passes with String.to_existing_atom" do
      file =
        create_temp_file("""
        defmodule Foo do
          def bar(x), do: String.to_existing_atom(x)
        end
        """)

      assert :ok = Zero.check([file], [])
    after
      cleanup_temp_files()
    end

    test "detects bare rescue" do
      file =
        create_temp_file("""
        defmodule Foo do
          def bar do
            something()
          rescue
            _ -> :error
          end
        end
        """)

      assert {:violations, violations} = Zero.check([file], [])
      assert Enum.any?(violations, &(&1.check == "BARE_RESCUE"))
    after
      cleanup_temp_files()
    end

    test "respects ZERO:EXEMPT marker" do
      file =
        create_temp_file("""
        # ZERO:EXEMPT
        defmodule Foo do
          def bar(x), do: String.to_atom(x)
        end
        """)

      assert :ok = Zero.check([file], [])
    after
      cleanup_temp_files()
    end

    test "detects unsafe binary_to_term" do
      file =
        create_temp_file("""
        defmodule Foo do
          def bar(data), do: :erlang.binary_to_term(data)
        end
        """)

      assert {:violations, violations} = Zero.check([file], [])
      assert Enum.any?(violations, &(&1.check == "UNSAFE_DESERIALIZE"))
    after
      cleanup_temp_files()
    end

    test "passes with safe binary_to_term" do
      file =
        create_temp_file("""
        defmodule Foo do
          def bar(data), do: :erlang.binary_to_term(data, [:safe])
        end
        """)

      assert :ok = Zero.check([file], [])
    after
      cleanup_temp_files()
    end
  end

  # ============================================================
  # PERF Pillar Tests
  # ============================================================

  describe "Perf pillar" do
    test "detects Enum.count for emptiness" do
      file =
        create_temp_file("""
        defmodule Foo do
          def bar(list) do
            if Enum.count(list) == 0, do: :empty
          end
        end
        """)

      assert {:violations, violations} = Perf.check([file], [])
      assert Enum.any?(violations, &(&1.check == "ENUM_COUNT_EMPTY"))
    after
      cleanup_temp_files()
    end

    test "detects unbounded Repo.all" do
      file =
        create_temp_file("""
        defmodule Foo do
          def bar do
            Repo.all(query)
          end
        end
        """)

      assert {:violations, violations} = Perf.check([file], [])
      assert Enum.any?(violations, &(&1.check == "UNBOUNDED_QUERY"))
    after
      cleanup_temp_files()
    end

    test "passes Repo.all with limit" do
      file =
        create_temp_file("""
        defmodule Foo do
          def bar do
            query
            |> limit(100)
            |> Repo.all()
          end
        end
        """)

      assert :ok = Perf.check([file], [])
    after
      cleanup_temp_files()
    end
  end

  # ============================================================
  # SEAL Pillar Tests
  # ============================================================

  describe "Seal pillar" do
    test "detects SQL injection via fragment" do
      file =
        create_temp_file("""
        defmodule Foo do
          def bar(value) do
            fragment("column = '\#{value}'")
          end
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "SQL_INJECTION"))
    after
      cleanup_temp_files()
    end

    test "detects Code.eval_string" do
      file =
        create_temp_file("""
        defmodule Foo do
          def bar(code), do: Code.eval_string(code)
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "CODE_INJECTION"))
    after
      cleanup_temp_files()
    end
  end

  # ============================================================
  # DOCS Pillar Tests
  # ============================================================

  describe "Docs pillar" do
    test "detects missing @moduledoc" do
      file =
        create_temp_file("""
        defmodule Foo do
          def bar, do: :ok
        end
        """)

      assert {:violations, violations} = Docs.check([file], [])
      assert Enum.any?(violations, &(&1.check == "MISSING_MODULEDOC"))
    after
      cleanup_temp_files()
    end

    test "passes with @moduledoc" do
      file =
        create_temp_file("""
        defmodule Foo do
          @moduledoc "Foo module"

          @doc "Does bar"
          @spec bar() :: :ok
          def bar, do: :ok
        end
        """)

      result = Docs.check([file], [])
      # Should not have MISSING_MODULEDOC
      case result do
        :ok -> assert true
        {:violations, vs} -> refute Enum.any?(vs, &(&1.check == "MISSING_MODULEDOC"))
      end
    after
      cleanup_temp_files()
    end
  end

  # ============================================================
  # NMND Pillar Tests
  # ============================================================

  describe "Nmnd pillar" do
    test "detects TODO in code" do
      file =
        create_temp_file("""
        defmodule Foo do
          def bar do
            TODO implement this
          end
        end
        """)

      assert {:violations, violations} = Nmnd.check([file], [])
      assert Enum.any?(violations, &(&1.check == "TODO"))
    after
      cleanup_temp_files()
    end

    test "allows TODO in comments" do
      file =
        create_temp_file("""
        defmodule Foo do
          # TODO: this is fine in a comment
          def bar, do: :ok
        end
        """)

      assert :ok = Nmnd.check([file], [])
    after
      cleanup_temp_files()
    end
  end

  # ============================================================
  # RDME Pillar Tests
  # ============================================================

  # Helpers.app_dirs/0 globs apps/*/mix.exs from the cwd, which finds nothing
  # under app-level `mix test`; check_presence([]) == [] then passed whatever
  # the code did. The app directories are resolved from @app_dir instead.
  defp umbrella_app_dirs do
    [Path.dirname(@app_dir), "*", "mix.exs"]
    |> Path.join()
    |> Path.wildcard()
    |> Enum.map(&Path.dirname/1)
    |> Enum.sort()
  end

  describe "Rdme pillar" do
    test "check_presence finds apps with README" do
      dirs = Enum.take(umbrella_app_dirs(), 5)
      assert length(dirs) == 5
      violations = Rdme.check_presence(dirs)
      # All existing apps should have READMEs (100% coverage)
      assert violations == []
    end

    test "check_presence reports an app directory without README" do
      dir = Path.join(System.tmp_dir!(), "rdme_probe_#{:erlang.unique_integer([:positive])}")
      File.mkdir_p!(dir)
      on_exit(fn -> File.rm_rf!(dir) end)

      assert [%{check: "MISSING_README"}] = Rdme.check_presence([dir])
    end

    test "check_content_quality validates structure" do
      dirs = Enum.take(umbrella_app_dirs(), 5)
      violations = Rdme.check_content_quality(dirs)
      # Existing READMEs should be well-structured
      assert is_list(violations)
    end

    test "check_freshness detects module drift" do
      violations = Rdme.check_freshness([@app_dir])
      assert is_list(violations)
    end
  end

  # ============================================================
  # Remaining Pillar Tests (integration-level)
  # ============================================================

  describe "All pillars run without crash" do
    test "NWB pillar runs" do
      assert result = Nwb.check([], [])
      assert result == :ok
    end

    test "FLLM pillar runs" do
      assert result = Fllm.check([], [])
      assert result == :ok
    end

    test "M5M pillar runs" do
      assert result = M5m.check([], [])
      assert result == :ok
    end

    test "NCLB pillar runs" do
      result = Nclb.check([], [])
      assert result == :ok or match?({:violations, _list}, result)
    end

    test "NLLB finds no broken link in this app's top-level docs" do
      # `Nllb.check([], [])` globs relative to the cwd, so it judged this app's
      # docs under app-level `mix test` and the whole repository from the root.
      # It went red on two real broken links in apps/prismatic/AGENTS.md (#2118).
      # Naming the files makes the result the same from either directory.
      docs =
        ~w(AGENTS.md CLAUDE.md README.md)
        |> Enum.map(&Path.join(@app_dir, &1))
        |> Enum.filter(&File.regular?/1)

      assert Path.join(@app_dir, "AGENTS.md") in docs
      assert Enum.flat_map(docs, &Nllb.check_file/1) == []
    end

    test "NLLB check_file/1 reports a broken link" do
      # Control for the test above: the same entry point does report a link that
      # resolves to nothing, so an empty result there is a real pass.
      dir = Path.join(System.tmp_dir!(), "nllb_control_#{System.unique_integer([:positive])}")
      File.mkdir_p!(dir)
      md = Path.join(dir, "AGENTS.md")
      File.write!(md, "# Probe\n\nSee [gone](../../.claude/agents/registry.md).\n")

      try do
        assert [%{check: "BROKEN_LINK", line: 3, file: ^md}] = Nllb.check_file(md)
      after
        File.rm_rf!(dir)
      end
    end

    test "GITL pillar runs" do
      result = Gitl.check([], [])
      assert result == :ok or match?({:violations, _list}, result)
    end

    test "KNOW pillar runs" do
      assert result = Know.check([], [])
      assert result == :ok
    end

    test "DEPS pillar runs on all mix files" do
      result = Deps.check([], [])
      assert result == :ok or match?({:violations, _list}, result)
    end

    test "OTEL pillar runs" do
      assert result = Otel.check([], [])
      assert result == :ok
    end

    test "TACH pillar runs" do
      assert result = Tach.check([], [])
      assert result == :ok
    end
  end

  # ============================================================
  # Audit Snapshot Envelope Tests
  # ============================================================

  describe "build_audit_envelope/1" do
    test "produces summary with zero violations for all-pass data" do
      data = [
        %{pillar: :zero, status: "pass", violations: []},
        %{pillar: :perf, status: "pass", violations: []},
        %{pillar: :seal, status: "pass", violations: []}
      ]

      envelope = Mix.Tasks.Check.Doctrines.build_audit_envelope(data)

      assert envelope.summary.total_pillars == 3
      assert envelope.summary.passed == 3
      assert envelope.summary.failed == 0
      assert envelope.summary.total_violations == 0
      assert envelope.summary.per_pillar_violations == %{zero: 0, perf: 0, seal: 0}
      assert is_binary(envelope.generated_at)
      assert envelope.results == data
    end

    test "aggregates per-pillar violation counts when failures present" do
      data = [
        %{pillar: :zero, status: "pass", violations: []},
        %{
          pillar: :perf,
          status: "fail",
          violations: [
            %{file: "a.ex", line: 1, message: "v1"},
            %{file: "b.ex", line: 2, message: "v2"}
          ]
        },
        %{pillar: :seal, status: "fail", violations: [%{file: "c.ex", line: 3, message: "v3"}]}
      ]

      envelope = Mix.Tasks.Check.Doctrines.build_audit_envelope(data)

      assert envelope.summary.passed == 1
      assert envelope.summary.failed == 2
      assert envelope.summary.total_violations == 3
      assert envelope.summary.per_pillar_violations[:perf] == 2
      assert envelope.summary.per_pillar_violations[:seal] == 1
      assert envelope.summary.per_pillar_violations[:zero] == 0
    end

    test "generated_at is a valid ISO8601 timestamp" do
      envelope = Mix.Tasks.Check.Doctrines.build_audit_envelope([])
      assert {:ok, _, _} = DateTime.from_iso8601(envelope.generated_at)
    end
  end

  # ============================================================
  # Helpers for test file management
  # ============================================================

  @temp_dir "apps/_doctrine_test_tmp"

  defp create_temp_file(content) do
    File.mkdir_p!(Path.join(@temp_dir, "lib"))
    filename = "test_#{:erlang.unique_integer([:positive])}.ex"
    path = Path.join([@temp_dir, "lib", filename])
    File.write!(path, content)
    path
  end

  defp cleanup_temp_files do
    File.rm_rf!(@temp_dir)
  end
end
