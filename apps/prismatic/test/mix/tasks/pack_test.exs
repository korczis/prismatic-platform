defmodule Mix.Tasks.PackTest do
  @moduledoc """
  `mix pack` is a passthrough to `scripts/pack-sources.sh`. The properties
  worth pinning are therefore about the boundary, not about packing: that
  arguments cross it unchanged, and that the script's exit status crosses back.

  A stub script stands in for the real packer (via
  `config :prismatic, :pack_script_path`) so no archive is ever built here.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Pack
  alias Mix.Tasks.Pack.ScriptNotFoundError

  @moduletag :tmp_dir

  describe "execute/1 argument forwarding" do
    test "passes every argument through unchanged and in order", %{tmp_dir: tmp_dir} do
      use_stub!(tmp_dir, 0)

      args = ["--profile", "core", "--focus", "apps,docs", "--allow-dirty", "--dry-run"]

      output = capture_io(fn -> assert Pack.execute(args) == 0 end)

      assert forwarded_args(output) == args
    end

    test "forwards an argument containing spaces as a single argument", %{tmp_dir: tmp_dir} do
      use_stub!(tmp_dir, 0)

      output = capture_io(fn -> assert Pack.execute(["--intent", "two words"]) == 0 end)

      assert forwarded_args(output) == ["--intent", "two words"]
    end

    test "forwards no arguments when none were given", %{tmp_dir: tmp_dir} do
      use_stub!(tmp_dir, 0)

      output = capture_io(fn -> assert Pack.execute([]) == 0 end)

      assert forwarded_args(output) == []
    end

    test "forwards --help instead of printing its own help", %{tmp_dir: tmp_dir} do
      use_stub!(tmp_dir, 0)

      output = capture_io(fn -> assert Pack.execute(["--help"]) == 0 end)

      assert forwarded_args(output) == ["--help"]
    end

    test "runs the script from the umbrella root", %{tmp_dir: tmp_dir} do
      use_stub!(tmp_dir, 0)

      output = capture_io(fn -> assert Pack.execute([]) == 0 end)

      cwd = output |> String.split("\n") |> Enum.find_value(&capture_prefix(&1, "CWD:"))

      assert File.dir?(Path.join(cwd, "apps"))
      assert File.regular?(Path.join(cwd, "mix.exs"))
    end
  end

  describe "execute/1 exit status" do
    test "returns 0 when the script succeeds", %{tmp_dir: tmp_dir} do
      use_stub!(tmp_dir, 0)

      capture_io(fn -> assert Pack.execute([]) == 0 end)
    end

    test "returns the script's non-zero status", %{tmp_dir: tmp_dir} do
      use_stub!(tmp_dir, 7)

      capture_io(fn -> assert Pack.execute([]) == 7 end)
    end
  end

  describe "run/1" do
    test "exits the VM with the script's non-zero status", %{tmp_dir: tmp_dir} do
      script = write_stub!(tmp_dir, 7)

      assert {_output, 7} = run_task_in_subprocess(script)
    end

    test "exits the VM with 0 when the script succeeds", %{tmp_dir: tmp_dir} do
      script = write_stub!(tmp_dir, 0)

      assert {_output, 0} = run_task_in_subprocess(script)
    end
  end

  describe "missing script" do
    test "raises ScriptNotFoundError naming the resolved path", %{tmp_dir: tmp_dir} do
      missing = Path.join(tmp_dir, "does-not-exist.sh")
      put_script_path(missing)

      error = assert_raise ScriptNotFoundError, fn -> Pack.execute([]) end

      assert Exception.message(error) == "pack script not found: #{missing}"
    end
  end

  describe "Mix contract" do
    test "declares a non-empty @shortdoc" do
      shortdoc = Mix.Task.shortdoc(Pack)

      assert is_binary(shortdoc)
      assert shortdoc != ""
    end

    test "is registered with Mix as `mix pack`" do
      assert Mix.Task.get("pack") == Pack
    end
  end

  # Runs `Mix.Tasks.Pack.run/1` in a throwaway OS process so that
  # `System.halt/1` can be observed without killing the test VM.
  defp run_task_in_subprocess(script) do
    source = Path.expand("../../../lib/mix/tasks/pack.ex", __DIR__)

    code = """
    Mix.start()
    Application.put_env(:prismatic, :pack_script_path, #{inspect(script)})
    Code.require_file(#{inspect(source)})
    Mix.Tasks.Pack.run([])
    """

    System.cmd(System.find_executable("elixir"), ["-e", code], stderr_to_stdout: true)
  end

  defp use_stub!(tmp_dir, exit_code) do
    tmp_dir |> write_stub!(exit_code) |> put_script_path()
  end

  defp put_script_path(path) do
    Application.put_env(:prismatic, :pack_script_path, path)
    on_exit(fn -> Application.delete_env(:prismatic, :pack_script_path) end)
    path
  end

  defp write_stub!(tmp_dir, exit_code) do
    path = Path.join(tmp_dir, "pack-stub-#{exit_code}.sh")

    File.write!(path, """
    #!/usr/bin/env bash
    for arg in "$@"; do
      printf 'ARG:%s\\n' "$arg"
    done
    printf 'CWD:%s\\n' "$PWD"
    exit #{exit_code}
    """)

    File.chmod!(path, 0o755)
    path
  end

  defp forwarded_args(output) do
    output
    |> String.split("\n")
    |> Enum.flat_map(fn line ->
      case capture_prefix(line, "ARG:") do
        nil -> []
        arg -> [arg]
      end
    end)
  end

  defp capture_prefix(line, prefix) do
    if String.starts_with?(line, prefix) do
      String.replace_prefix(line, prefix, "")
    else
      nil
    end
  end
end
