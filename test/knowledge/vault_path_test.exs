defmodule Knowledge.VaultPathTest do
  use ExUnit.Case, async: true

  alias Knowledge.{Node, VaultPath}

  defp node(id, title, kind, path, status \\ :unknown) do
    %Node{id: id, title: title, kind: kind, status: status, source: %{path: path}}
  end

  describe "assign/1" do
    test "places nodes into their kind-based top-level folder" do
      nodes = [
        node("doc:a", "A", :adr, "docs/adrs/a.md"),
        node("doc:b", "B", :policy, "aiad/policies/b.md"),
        node("doc:c", "C", :component_documentation, "apps/foo/README.md")
      ]

      [a, b, c] = VaultPath.assign(nodes)

      assert String.starts_with?(a.note_path, "Decisions/")
      assert String.starts_with?(b.note_path, "Decisions/")
      assert String.starts_with?(c.note_path, "Components/")
    end

    test "superseded/deprecated status routes to Archive regardless of kind" do
      nodes = [node("doc:a", "A", :guide, "docs/guides/a.md", :superseded)]
      [a] = VaultPath.assign(nodes)
      assert String.starts_with?(a.note_path, "Archive/")
    end

    test "sanitizes unsafe filesystem characters out of titles" do
      nodes = [node("doc:a", "A: B / C?", :guide, "docs/a.md")]
      [a] = VaultPath.assign(nodes)
      refute String.contains?(Path.basename(a.note_path), "/")
      refute String.contains?(Path.basename(a.note_path), "?")
    end

    test "disambiguates title collisions deterministically, guaranteeing uniqueness" do
      # Two different source files landing in the same folder with the same
      # sanitized title AND the same 2-segment parent directory — the case
      # that broke the naive first version of this disambiguation.
      nodes = [
        node("doc:a", "Same Title", :report, "docs/reports/x/deep/one.md"),
        node("doc:b", "Same Title", :report, "docs/reports/x/deep/two.md")
      ]

      placed = VaultPath.assign(nodes)
      paths = Enum.map(placed, & &1.note_path)

      assert length(Enum.uniq(paths)) == 2
    end

    test "disambiguates three-way collisions uniquely" do
      nodes =
        for n <- 1..5 do
          node("doc:#{n}", "Dup", :guide, "docs/x/dir#{n}/f#{n}.md")
        end

      placed = VaultPath.assign(nodes)
      paths = Enum.map(placed, & &1.note_path)
      assert length(Enum.uniq(paths)) == 5
    end

    test "disambiguates a doubly-colliding case where the short suffix also matches" do
      # Both nodes share folder + sanitized title AND the same 2-segment
      # disambiguation_suffix ("shared/parent"), so the short-suffix pass
      # alone cannot tell them apart — this forces the full_path_suffix
      # fallback, which must still produce distinct paths even though the
      # readable "path -> ' - '" substitution alone is not injective (a
      # literal "-" in one segment can collide with a "/" in another).
      nodes = [
        node("doc:a", "Same", :guide, "docs/shared/parent/a-b.md"),
        node("doc:b", "Same", :guide, "docs/shared/parent/a/b.md")
      ]

      placed = VaultPath.assign(nodes)
      paths = Enum.map(placed, & &1.note_path)

      assert length(Enum.uniq(paths)) == 2
    end

    test "the full_path_suffix fallback is unique across many paths whose readable form could collide" do
      # A broader sweep: many source paths sharing folder+title+2-segment
      # suffix, with path segments deliberately containing both "-" and
      # nested "/" so the readable substitution alone is stress-tested.
      nodes =
        for n <- 1..20 do
          node("doc:#{n}", "Same", :guide, "docs/shared/parent/seg-#{n}/a-b/c.md")
        end

      placed = VaultPath.assign(nodes)
      paths = Enum.map(placed, & &1.note_path)

      assert length(Enum.uniq(paths)) == 20
    end

    test "is idempotent — re-running assign/1 on already-placed nodes yields the same paths" do
      nodes = [
        node("doc:a", "A", :adr, "docs/adrs/a.md"),
        node("doc:b", "A", :adr, "docs/adrs/b.md")
      ]

      first_pass = VaultPath.assign(nodes)
      second_pass = VaultPath.assign(nodes)

      assert Enum.map(first_pass, & &1.note_path) |> Enum.sort() ==
               Enum.map(second_pass, & &1.note_path) |> Enum.sort()
    end

    test "is order-independent — the same node set in a different input order yields the same id -> note_path mapping" do
      # An AI review pass flagged that assign/1 groups via Enum.group_by,
      # whose disambiguation logic is documented as order-independent but
      # was not actually asserted anywhere. Shuffling the input list and
      # comparing the resulting id -> note_path map (not list order, which
      # legitimately differs) makes that invariant explicit.
      nodes =
        Enum.shuffle(
          for n <- 1..12 do
            # Deliberately mix genuine collisions (same title/folder) with
            # unique nodes, so both code paths (direct assignment and the
            # disambiguation branch) are exercised under reordering.
            title = if rem(n, 3) == 0, do: "Shared Title", else: "Unique #{n}"
            node("doc:#{n}", title, :guide, "docs/x/dir#{n}/f#{n}.md")
          end
        )

      mapping_a = nodes |> VaultPath.assign() |> Map.new(&{&1.id, &1.note_path})
      mapping_b = nodes |> Enum.shuffle() |> VaultPath.assign() |> Map.new(&{&1.id, &1.note_path})
      mapping_c = nodes |> Enum.reverse() |> VaultPath.assign() |> Map.new(&{&1.id, &1.note_path})

      assert mapping_a == mapping_b
      assert mapping_a == mapping_c
    end
  end
end
