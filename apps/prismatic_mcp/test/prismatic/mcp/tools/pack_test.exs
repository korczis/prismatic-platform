defmodule Prismatic.MCP.Tools.PackTest do
  @moduledoc """
  Tests for the pack MCP tools.

  These tools are passthroughs over `scripts/pack-sources.sh`, so the things
  worth asserting are the passthrough properties: arguments arrive at the
  script byte-for-byte, a failing script produces a failing result, and the
  advertised schema promises nothing the script cannot honour.

  No test runs the real script. A stub is substituted through
  `config :prismatic, :pack_script_path`, which is what makes these tests take
  milliseconds instead of minutes and keeps them from writing hundreds of MB.
  """

  # Substitutes the script path through application env, which is global.
  use ExUnit.Case, async: false

  alias Prismatic.MCP.Tools.Pack

  @deprecated_flags ~w(garden mycelial osint split split_size quality upload focus)

  setup do
    dir = Path.join(System.tmp_dir!(), "pack-mcp-test-#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)

    on_exit(fn ->
      Application.delete_env(:prismatic, :pack_script_path)
      File.rm_rf(dir)
    end)

    {:ok, dir: dir, args_file: Path.join(dir, "recorded-args")}
  end

  # Installs a stub in place of the real script. The stub records every
  # argument it receives, NUL-separated so no argument content can be confused
  # with a separator, then writes to both streams and exits with `exit_code`.
  defp install_stub(context, opts \\ []) do
    exit_code = Keyword.get(opts, :exit, 0)
    stdout = Keyword.get(opts, :stdout, "stub-stdout")
    stderr = Keyword.get(opts, :stderr, "stub-stderr")
    path = Path.join(context.dir, "stub-pack.sh")

    File.write!(path, """
    #!/usr/bin/env bash
    : > '#{context.args_file}'
    for arg in "$@"; do printf '%s\\0' "$arg" >> '#{context.args_file}'; done
    printf '%s' '#{stdout}'
    printf '%s' '#{stderr}' >&2
    exit #{exit_code}
    """)

    Application.put_env(:prismatic, :pack_script_path, path)
    path
  end

  # Each argument is written with a trailing NUL, so splitting yields one
  # trailing empty element that is not an argument. Dropping exactly that
  # element (rather than trimming) keeps an empty-string argument visible.
  defp recorded_args(context) do
    context.args_file
    |> File.read!()
    |> String.split("\0")
    |> List.delete_at(-1)
  end

  defp script_ran?(context), do: File.exists?(context.args_file)

  describe "tool_definitions/0" do
    test "advertises exactly the four tools that map to a script invocation" do
      names = Enum.map(Pack.tool_definitions(), & &1["name"])

      assert names == ["pack.create", "pack.fast", "pack.full", "pack.estimate"]
    end

    test "does not advertise pack.status, which maps to no script operation" do
      names = Enum.map(Pack.tool_definitions(), & &1["name"])

      refute "pack.status" in names
    end

    test "every tool advertises args and nothing else" do
      for definition <- Pack.tool_definitions() do
        schema = definition["inputSchema"]

        assert Map.keys(schema["properties"]) == ["args"],
               "#{definition["name"]} advertises #{inspect(Map.keys(schema["properties"]))}"

        assert schema["additionalProperties"] == false,
               "#{definition["name"]} would silently accept unknown parameters"

        assert schema["properties"]["args"]["type"] == "array"
        assert schema["properties"]["args"]["items"] == %{"type" => "string"}
      end
    end

    test "no tool advertises a parameter the script does not honour" do
      advertised =
        Pack.tool_definitions()
        |> Enum.flat_map(fn definition -> Map.keys(definition["inputSchema"]["properties"]) end)
        |> MapSet.new()

      for flag <- @deprecated_flags do
        refute MapSet.member?(advertised, flag),
               "#{flag} is a deprecated no-op or means something else in the script"
      end

      assert MapSet.to_list(advertised) == ["args"]
    end
  end

  describe "argument passthrough" do
    test "pack.create forwards arguments unchanged and in order", context do
      install_stub(context)

      given = ["--profile", "llm-max", "--exclude", "a b*c'd", "--allow-dirty"]

      assert {:ok, result} = Pack.execute_tool("pack.create", %{"args" => given})
      assert recorded_args(context) == given
      assert result.args == given
    end

    test "pack.create with no arguments invokes the script with none", context do
      install_stub(context)

      assert {:ok, _result} = Pack.execute_tool("pack.create", %{})
      assert recorded_args(context) == []
    end

    test "pack.fast prepends --profile core ahead of caller arguments", context do
      install_stub(context)

      assert {:ok, _result} = Pack.execute_tool("pack.fast", %{"args" => ["--dry-run"]})
      assert recorded_args(context) == ["--profile", "core", "--dry-run"]
    end

    test "pack.full prepends --profile full ahead of caller arguments", context do
      install_stub(context)

      assert {:ok, _result} = Pack.execute_tool("pack.full", %{"args" => ["--json"]})
      assert recorded_args(context) == ["--profile", "full", "--json"]
    end

    test "pack.estimate prepends --estimate ahead of caller arguments", context do
      install_stub(context)

      assert {:ok, _result} =
               Pack.execute_tool("pack.estimate", %{"args" => ["--profile", "core"]})

      assert recorded_args(context) == ["--estimate", "--profile", "core"]
    end

    test "atom-keyed params are accepted from in-process callers", context do
      install_stub(context)

      assert {:ok, _result} = Pack.execute_tool("pack.create", %{args: ["--version"]})
      assert recorded_args(context) == ["--version"]
    end
  end

  describe "exit status and streams" do
    test "a zero exit returns stdout and stderr as separate fields", context do
      install_stub(context, stdout: "on-stdout", stderr: "on-stderr")

      assert {:ok, result} = Pack.execute_tool("pack.create", %{"args" => []})
      assert result.exit_status == 0
      assert result.stdout == "on-stdout"
      assert result.stderr == "on-stderr"
    end

    test "a non-zero exit is an error result, never a success shape", context do
      install_stub(context, exit: 3, stdout: "partial work", stderr: "boom: profile unknown")

      assert {:error, error} =
               Pack.execute_tool("pack.create", %{"args" => ["--profile", "nope"]})

      assert error.code == "PACK_SCRIPT_FAILED"
      assert error.exit_status == 3
      assert error.stdout == "partial work"
      assert error.stderr == "boom: profile unknown"
      assert error.message =~ "boom: profile unknown"
    end

    test "a non-zero exit from a prepended-flag tool also fails", context do
      install_stub(context, exit: 1)

      assert {:error, %{code: "PACK_SCRIPT_FAILED", exit_status: 1}} =
               Pack.execute_tool("pack.fast", %{"args" => []})
    end
  end

  describe "rejected input" do
    test "an unknown parameter is rejected rather than ignored", context do
      install_stub(context)

      assert {:error, error} =
               Pack.execute_tool("pack.create", %{"args" => [], "garden" => true})

      assert error.code == "PACK_UNKNOWN_PARAMETERS"
      assert error.message =~ "garden"
      refute script_ran?(context), "the script must not run when parameters are rejected"
    end

    test "an unknown atom-keyed parameter is rejected too", context do
      install_stub(context)

      assert {:error, %{code: "PACK_UNKNOWN_PARAMETERS"}} =
               Pack.execute_tool("pack.create", %{args: [], quality: true})

      refute script_ran?(context)
    end

    test "a non-string argument is rejected rather than coerced", context do
      install_stub(context)

      assert {:error, error} = Pack.execute_tool("pack.create", %{"args" => ["--depth", 100]})
      assert error.code == "PACK_INVALID_ARGUMENTS"
      refute script_ran?(context)
    end

    test "args that is not a list is rejected", context do
      install_stub(context)

      assert {:error, %{code: "PACK_INVALID_ARGUMENTS"}} =
               Pack.execute_tool("pack.create", %{"args" => "--profile core"})

      refute script_ran?(context)
    end

    test "an unknown tool name is an error", context do
      install_stub(context)

      assert {:error, error} = Pack.execute_tool("pack.status", %{"args" => []})
      assert error.code == "PACK_UNKNOWN_TOOL"
      refute script_ran?(context)
    end

    test "a missing script is reported, not treated as an empty pack", context do
      Application.put_env(:prismatic, :pack_script_path, Path.join(context.dir, "absent.sh"))

      assert {:error, error} = Pack.execute_tool("pack.create", %{"args" => []})
      assert error.code == "PACK_SCRIPT_NOT_FOUND"
      assert error.message =~ "absent.sh"
    end
  end
end
