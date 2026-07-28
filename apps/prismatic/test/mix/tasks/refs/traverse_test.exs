defmodule Mix.Tasks.Refs.TraverseTest do
  use Prismatic.DataCase, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Refs.Traverse
  alias Prismatic.Evidence.Reference.{Edge, Node}

  describe "run/1" do
    test "traverses outgoing references up to the given depth" do
      a = new_node!("traverse.a")
      b = new_node!("traverse.b")
      c = new_node!("traverse.c")
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: c.id, edge_type: :cites})

      output = capture_io(fn -> Traverse.run(["traverse.a", "--depth=3"]) end)

      assert output =~ "traverse.a"
      assert output =~ "traverse.b"
      assert output =~ "traverse.c"
    end

    test "filters by --edge-type" do
      a = new_node!("traverse.filter.a")
      b = new_node!("traverse.filter.b")
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :references})

      output = capture_io(fn -> Traverse.run(["traverse.filter.a", "--edge-type=cites"]) end)

      refute output =~ "traverse.filter.b"
    end

    test "rejects an unrecognized --edge-type cleanly instead of silently ignoring the filter" do
      _a = new_node!("traverse.bogus")

      {output, exit_reason} =
        with_io_and_exit(fn -> Traverse.run(["traverse.bogus", "--edge-type=not_a_type"]) end)

      assert output =~ "unrecognized --edge-type"
      assert exit_reason == {:shutdown, 1}
    end

    test "supports --json output" do
      a = new_node!("traverse.json.a")

      output = capture_io(fn -> Traverse.run(["traverse.json.a", "--json"]) end)

      assert {:ok, %{"nodes" => nodes, "truncated" => false}} = Jason.decode(output)
      assert Enum.any?(nodes, &(&1["canonical_id"] == a.canonical_id))
    end
  end

  defp new_node!(canonical_id, kind \\ :document) do
    {:ok, node} = Node.upsert(%{canonical_id: canonical_id, kind: kind, title: canonical_id})
    node
  end

  # CLI tasks call `exit({:shutdown, 1})` on error paths — letting that
  # propagate would kill the test process itself, not just the code under
  # test. `catch :exit, reason ->` intercepts a same-process exit signal
  # (unlike Process trap_exit, this works via the `catch` special form and
  # needs no linked/monitoring process), so the test can assert on the exit
  # reason instead of crashing.
  # Mix.shell().error/1 writes to :stderr, Mix.shell().info/1 to :stdio —
  # capture_io/1's single-arg form only intercepts :stdio, so a naive
  # single capture misses whichever channel isn't :stdio. Nest independent
  # captures for both devices and combine them, so the caller can assert
  # on either without knowing in advance which channel the code under test
  # used.
  defp with_io_and_exit(fun) do
    test_pid = self()

    stderr =
      capture_io(:stderr, fn ->
        stdio =
          capture_io(fn ->
            try do
              fun.()
              send(test_pid, {:with_io_and_exit_result, :no_exit})
            catch
              :exit, reason -> send(test_pid, {:with_io_and_exit_result, {:exit, reason}})
            end
          end)

        send(test_pid, {:with_io_and_exit_stdio, stdio})
      end)

    stdio =
      receive do
        {:with_io_and_exit_stdio, s} -> s
      after
        0 -> ""
      end

    reason =
      receive do
        {:with_io_and_exit_result, {:exit, r}} -> r
        {:with_io_and_exit_result, :no_exit} -> nil
      after
        1000 -> :timeout
      end

    {stdio <> stderr, reason}
  end
end
