defmodule Mix.Tasks.Pack.ChatgptTest do
  @moduledoc """
  `mix pack.chatgpt` is `mix pack` with `--profile chatgpt` prepended. The only behaviour of
  its own is that prepend, so that is what is pinned here, against a stub
  script rather than the real packer.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Pack

  @moduletag :tmp_dir

  @prepended ["--profile", "chatgpt"]

  describe "run/1" do
    test "prepends `--profile chatgpt` when no arguments are given", %{tmp_dir: tmp_dir} do
      use_stub!(tmp_dir)

      output = capture_io(fn -> assert Pack.Chatgpt.run([]) == :ok end)

      assert forwarded_args(output) == @prepended
    end

    test "keeps caller arguments after the prepended ones", %{tmp_dir: tmp_dir} do
      use_stub!(tmp_dir)

      output = capture_io(fn -> assert Pack.Chatgpt.run(["--dry-run", "--json"]) == :ok end)

      assert forwarded_args(output) == @prepended ++ ["--dry-run", "--json"]
    end
  end

  describe "Mix contract" do
    test "declares a non-empty @shortdoc" do
      shortdoc = Mix.Task.shortdoc(Pack.Chatgpt)

      assert is_binary(shortdoc)
      assert shortdoc != ""
    end

    test "is registered with Mix as `mix pack.chatgpt`" do
      assert Mix.Task.get("pack.chatgpt") == Pack.Chatgpt
    end
  end

  defp use_stub!(tmp_dir) do
    path = Path.join(tmp_dir, "pack-stub.sh")

    File.write!(path, """
    #!/usr/bin/env bash
    for arg in "$@"; do
      printf 'ARG:%s\\n' "$arg"
    done
    exit 0
    """)

    File.chmod!(path, 0o755)
    Application.put_env(:prismatic, :pack_script_path, path)
    on_exit(fn -> Application.delete_env(:prismatic, :pack_script_path) end)
    path
  end

  defp forwarded_args(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.starts_with?(&1, "ARG:"))
    |> Enum.map(&String.replace_prefix(&1, "ARG:", ""))
  end
end
