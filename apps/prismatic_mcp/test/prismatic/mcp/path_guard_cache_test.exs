defmodule Prismatic.MCP.PathGuardCacheTest do
  @moduledoc """
  Regression tests for #2126: PathGuard touched the filesystem on every check.

  - `project_root/0` walked from the Mix project up to the umbrella root (`File.regular?/1`
    and `File.dir?/1` per level) on every call, and every path check calls it.
  - Every allow and deny pattern ran `Path.wildcard/2` against the VM's working directory
    (`apps/**/*`, `_build/**/*`: whole trees), and a pattern counted only when that walk found
    something, so the verdict depended on where the VM was started.

  The tests trace calls from this process into Erlang's `:file` module, which every
  filesystem access from Elixir's `File` and `Path.wildcard/2` goes through. The trace
  messages go to a separate collector process.
  """

  # Why async: false: the tests reset a VM-wide cache, change the working directory and set
  # a global trace pattern on :file.
  use ExUnit.Case, async: false

  alias Prismatic.MCP.PathGuard

  # This file lives at <checkout>/apps/prismatic_mcp/test/prismatic/mcp/.
  @checkout Path.expand("../../../../..", __DIR__)

  setup do
    saved_config = Application.fetch_env(:prismatic_mcp, :path_guard)
    Application.delete_env(:prismatic_mcp, :path_guard)
    PathGuard.reset_project_root()

    on_exit(fn ->
      case saved_config do
        {:ok, value} -> Application.put_env(:prismatic_mcp, :path_guard, value)
        :error -> Application.delete_env(:prismatic_mcp, :path_guard)
      end

      PathGuard.reset_project_root()
    end)

    :ok
  end

  describe "project_root/0" do
    test "resolves the umbrella root once, then touches no file" do
      assert PathGuard.project_root() == @checkout

      assert file_calls(fn -> assert PathGuard.project_root() == @checkout end) == []
    end

    # Positive control for the test above: the trace does see the resolution's file checks.
    test "reset_project_root/0 makes the next call resolve from the filesystem again" do
      _ = PathGuard.project_root()
      assert :ok = PathGuard.reset_project_root()

      calls = file_calls(fn -> assert PathGuard.project_root() == @checkout end)

      assert Enum.any?(calls, &match?({:read_file_info, _arity}, &1)),
             "expected the resolution to stat files, traced: #{inspect(calls)}"
    end

    test "a configured :project_root wins over the cached root" do
      _ = PathGuard.project_root()
      Application.put_env(:prismatic_mcp, :path_guard, %{project_root: "/configured/root"})

      assert PathGuard.project_root() == "/configured/root"
    end

    # Config files write the entry as a keyword list, with `project_root: nil` meaning
    # "compute it". Map.merge/2 raised BadMapError on the list.
    test "a keyword-list config with project_root: nil uses the computed root" do
      Application.put_env(:prismatic_mcp, :path_guard, [
        {:project_root, nil},
        {:allowed_read_patterns, ["mix.exs"]}
      ])

      assert PathGuard.project_root() == @checkout
      assert {:ok, path} = PathGuard.validate_read_path("mix.exs")
      assert path == Path.join(@checkout, "mix.exs")
      assert {:error, _} = PathGuard.validate_read_path("apps/prismatic_mcp/mix.exs")
    end
  end

  describe "path checks" do
    test "validating paths reads no file and walks no directory" do
      _ = PathGuard.project_root()

      calls =
        file_calls(fn ->
          assert {:ok, _} = PathGuard.validate_read_path("apps/prismatic_mcp/mix.exs")
          assert {:error, _} = PathGuard.validate_write_path("_build/prod/lib/app.beam")
          assert PathGuard.within_project?("apps/prismatic_mcp/lib")
        end)

      assert calls == []
    end

    test "the verdict does not depend on the working directory" do
      empty_dir =
        Path.join(System.tmp_dir!(), "path-guard-cwd-#{System.unique_integer([:positive])}")

      File.mkdir_p!(empty_dir)
      on_exit(fn -> File.rm_rf!(empty_dir) end)
      _ = PathGuard.project_root()

      File.cd!(empty_dir, fn ->
        assert {:ok, read} = PathGuard.validate_read_path("apps/prismatic_mcp/mix.exs")
        assert read == Path.join(@checkout, "apps/prismatic_mcp/mix.exs")

        new_file = "tmp/path-guard-#{System.unique_integer([:positive])}/new.txt"
        assert {:ok, _} = PathGuard.validate_write_path(new_file)

        assert {:error, denied} = PathGuard.validate_write_path("_build/prod/lib/app.beam")
        assert denied =~ "denied by security policy"
      end)
    end

    # `**` matches zero or more directories, as in Path.wildcard/2: a file directly under an
    # allowed prefix is allowed, and one directly under a denied prefix is denied. Translating
    # `**/` to `.*/` would demand a subdirectory and refuse config/config.exs.
    test "a ** pattern matches files directly under its prefix" do
      for path <- ["config/config.exs", "docs/README.md", ".claude/settings.json"] do
        assert {:ok, read} = PathGuard.validate_read_path(path), "refused #{path}"
        assert read == Path.join(@checkout, path)
      end

      assert {:ok, _} = PathGuard.validate_write_path("tmp/one-level.txt")

      for path <- ["_build/app.beam", ".git/config", "deps/mix.lock"] do
        assert {:error, denied} = PathGuard.validate_read_path(path)
        assert denied =~ "denied by security policy", "#{path}: #{denied}"
      end

      assert {:error, _} = PathGuard.validate_read_path("configx/config.exs")
    end

    # The regex alone decides now, so it must honour every glob construct Path.wildcard/2
    # does. An escaped `{pem,key}` would never match, and a deny pattern written with it
    # would stop denying.
    test "brace alternatives, character classes and ? follow Path.wildcard/2" do
      Application.put_env(:prismatic_mcp, :path_guard,
        allowed_read_patterns: [
          "config/*.{exs,yaml}",
          "docs/[a-c,x]*.md",
          "q/?.txt",
          "lit/{open",
          "apps/**/*"
        ],
        denied_patterns: ["**/*.{pem,key}", "secrets/[0-9]*"]
      )

      for path <- ["config/dev.exs", "config/ci.yaml", "docs/b.md", "docs/x.md", "q/a.txt"] do
        assert {:ok, _} = PathGuard.validate_read_path(path), "refused #{path}"
      end

      assert {:ok, _} = PathGuard.validate_read_path("lit/{open")
      assert {:ok, _} = PathGuard.validate_read_path("apps/web/server.crt")

      for path <- ["config/dev.json", "docs/d.md", "docs/,.md", "q/ab.txt", "q/a/b.txt"] do
        assert {:error, refused} = PathGuard.validate_read_path(path)
        assert refused =~ "not in allowed patterns", "#{path}: #{refused}"
      end

      for path <- ["apps/web/server.pem", "apps/web/server.key", "server.pem", "secrets/1a"] do
        assert {:error, denied} = PathGuard.validate_read_path(path)
        assert denied =~ "denied by security policy", "#{path}: #{denied}"
      end
    end

    test "nested braces, ** inside an alternative, classes, non-ASCII and mid-segment **" do
      Application.put_env(:prismatic_mcp, :path_guard,
        allowed_read_patterns: [
          "n/{a,b{c,d}}.txt",
          "alt/{x/**/*.ex,*.md}",
          "cls/[},]*",
          "ü/*.txt",
          "mid/a**b"
        ],
        denied_patterns: []
      )

      allowed = [
        "n/a.txt",
        "n/bc.txt",
        "n/bd.txt",
        "alt/x/z.ex",
        "alt/x/y/z.ex",
        "alt/r.md",
        "cls/}a",
        "ü/a.txt",
        "mid/axyzb"
      ]

      for path <- allowed do
        assert {:ok, _} = PathGuard.validate_read_path(path), "refused #{path}"
      end

      # `[},]` lists only `}`: commas separate the characters. `a**b` is a plain `*`.
      refused = ["n/b.txt", "alt/q/r.md", "cls/,a", "u/a.txt", "mid/ax/yb"]

      for path <- refused do
        assert {:error, reason} = PathGuard.validate_read_path(path)
        assert reason =~ "not in allowed patterns", "#{path}: #{reason}"
      end
    end

    # `$` matches before a trailing newline and `.` stops at one, so without `\z` and dotall a
    # newline in a path name would pass an exact allow pattern or slip past a deny pattern.
    test "a newline in a path neither passes an exact pattern nor escapes a deny" do
      Application.put_env(:prismatic_mcp, :path_guard,
        allowed_read_patterns: ["*/*/*", "mix.exs"],
        denied_patterns: ["secret/**/*"]
      )

      assert {:ok, _} = PathGuard.validate_read_path("mix.exs")
      assert {:error, refused} = PathGuard.validate_read_path("mix.exs\n")
      assert refused =~ "not in allowed patterns"

      assert {:error, denied} = PathGuard.validate_read_path("secret/a\nb/c")
      assert denied =~ "denied by security policy"
    end
  end

  # Runs `fun` with call tracing on every :file function for this process only, and returns
  # the {function, arity} of each call it made, in order.
  #
  # Why a separate tracer process: a process that is its own tracer receives no trace
  # messages (measured on OTP 28), so with self() as the tracer every "no :file call"
  # assertion here would pass whatever the code did. The positive control above proves the
  # trace sees the resolution's file checks.
  defp file_calls(fun) do
    traced = self()
    tracer = spawn_link(fn -> collect_file_calls([]) end)

    :erlang.trace_pattern({:file, :_, :_}, true, [:global])
    :erlang.trace(traced, true, [:call, {:tracer, tracer}])

    try do
      fun.()
    after
      :erlang.trace(traced, false, [:call])
      :erlang.trace_pattern({:file, :_, :_}, false, [:global])
    end

    # Every trace message has reached the tracer once :trace_delivered arrives, so the dump
    # request below is queued behind all of them.
    ref = :erlang.trace_delivered(traced)

    receive do
      {:trace_delivered, ^traced, ^ref} -> :ok
    end

    send(tracer, {:dump, traced, ref})

    receive do
      {^ref, calls} -> calls
    end
  end

  defp collect_file_calls(acc) do
    receive do
      {:trace, _pid, :call, {:file, function, args}} ->
        collect_file_calls([{function, length(args)} | acc])

      {:dump, reply_to, ref} ->
        send(reply_to, {ref, Enum.reverse(acc)})
    end
  end
end
