defmodule Mix.Tasks.Refs.ScanTest do
  @moduledoc """
  Runs `refs.scan` against the real repository markdown tree (the same
  files NLLB validates), inside the DataCase sandbox transaction so
  nothing persists beyond the test. Assertions are deliberately structural
  (not exact node/edge counts, which would be fragile against an actively
  changing docs tree) — this test exists to prove the scan runs
  successfully end-to-end and produces real, resolvable structure, not to
  pin down the corpus's exact shape.
  """
  use Prismatic.DataCase, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Refs.Scan
  alias Prismatic.Evidence.Reference.Node

  describe "run/1" do
    test "scans real repo markdown and reports a structural summary" do
      output = capture_io(fn -> Scan.run([]) end)

      assert output =~ "Reference graph scan complete."
      assert output =~ "Markdown files discovered:"
      assert output =~ "Nodes upserted:"
    end

    test "upserts a node for CLAUDE.md (a stable, always-present fixture)" do
      capture_io(fn -> Scan.run([]) end)

      assert %{canonical_id: "CLAUDE.md", kind: :document} = Node.get_by_canonical_id("CLAUDE.md")
    end

    test "is idempotent — a second run creates no new edges for unchanged content" do
      capture_io(fn -> Scan.run(["--json"]) end)
      second_output = capture_io(fn -> Scan.run(["--json"]) end)

      assert {:ok, %{"edges_created" => 0}} = Jason.decode(second_output)
    end

    test "supports --json output with the expected stat keys" do
      output = capture_io(fn -> Scan.run(["--json"]) end)

      assert {:ok, stats} = Jason.decode(output)

      assert Map.keys(stats) |> Enum.sort() ==
               Enum.sort([
                 "files_scanned",
                 "nodes_upserted",
                 "edges_created",
                 "edges_already_tracked",
                 "links_broken"
               ])
    end
  end
end
