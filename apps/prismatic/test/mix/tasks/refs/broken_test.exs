defmodule Mix.Tasks.Refs.BrokenTest do
  use Prismatic.DataCase, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Refs.Broken
  alias Prismatic.Evidence.Reference.Node

  describe "run/1" do
    test "reports clean when every node's source_path exists" do
      {:ok, _node} =
        Node.upsert(%{
          canonical_id: "broken.cli.ok",
          kind: :document,
          title: "T",
          source_path: "mix.exs"
        })

      output = capture_io(fn -> Broken.run([]) end)

      assert output =~ "no broken references found"
    end

    test "reports a node with a dangling source_path" do
      {:ok, _node} =
        Node.upsert(%{
          canonical_id: "broken.cli.dangling",
          kind: :document,
          title: "T",
          source_path: "does/not/exist.ex"
        })

      {output, exit_reason} = with_io_and_exit(fn -> Broken.run([]) end)

      assert output =~ "BROKEN_REFERENCE_NODE_PATH"
      assert exit_reason == {:shutdown, 1}
    end

    test "supports --json output" do
      {:ok, _node} =
        Node.upsert(%{
          canonical_id: "broken.cli.json",
          kind: :document,
          title: "T",
          source_path: "still/missing.ex"
        })

      {output, _exit_reason} = with_io_and_exit(fn -> Broken.run(["--json"]) end)

      assert {:ok, [%{"check" => "BROKEN_REFERENCE_NODE_PATH"}]} = Jason.decode(output)
    end
  end

  defp with_io_and_exit(fun) do
    test_pid = self()

    output =
      capture_io(fn ->
        try do
          fun.()
          send(test_pid, {:with_io_and_exit_result, :no_exit})
        catch
          :exit, reason -> send(test_pid, {:with_io_and_exit_result, {:exit, reason}})
        end
      end)

    receive do
      {:with_io_and_exit_result, {:exit, reason}} -> {output, reason}
      {:with_io_and_exit_result, :no_exit} -> {output, nil}
    after
      1000 -> {output, :timeout}
    end
  end
end
