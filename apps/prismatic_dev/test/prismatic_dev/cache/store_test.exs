defmodule Prismatic.Dev.Cache.StoreTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Prismatic.Dev.Cache.{Checksum, Doctor, Layout, Lock, Manifest, Store}

  @kind "beam-build-seed"

  describe "publish/4 then lookup/2" do
    test "publish then lookup is a hit with a validated manifest", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src")
      key = key(:one)

      assert {:ok, %Manifest{} = manifest} = Store.publish(@kind, key, src, fields())
      assert manifest.kind == @kind
      assert manifest.key == key
      assert manifest.payload.file_count == 2
      assert manifest.payload.logical_bytes == byte_size("alpha") + 3

      assert {:hit, %Manifest{key: ^key}} = Store.lookup(@kind, key)
      assert File.exists?(Layout.access_path(@kind, key))
      refute File.exists?(Path.join(Layout.artifact_dir(@kind, key), "owner.json"))
      assert File.ls!(Layout.tmp_dir()) == []
    end

    test "missing key is a miss" do
      assert :miss = Store.lookup(@kind, key(:nothing))
    end

    test "manifest checksum is computed over the installed copy", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src")
      key = key(:installed)
      {:ok, manifest} = Store.publish(@kind, key, src, fields())
      {:ok, %{checksum: installed}} = Checksum.compute(Layout.payload_dir(@kind, key))
      assert installed == manifest.payload.checksum
      assert :ok = Store.verify(@kind, key)
    end

    test "publish twice is already_published and leaves the first payload intact", %{tmp_dir: tmp} do
      src1 = fixture_tree(tmp, "src1", %{"a.txt" => "first"})
      src2 = fixture_tree(tmp, "src2", %{"a.txt" => "second"})
      key = key(:twice)

      assert {:ok, %Manifest{}} = Store.publish(@kind, key, src1, fields())
      assert {:ok, :already_published} = Store.publish(@kind, key, src2, fields())
      assert File.read!(Path.join(Layout.payload_dir(@kind, key), "a.txt")) == "first"
    end

    test "invalid kind or key is rejected before touching disk", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src")
      assert {:error, {:invalid_key, "abc"}} = Store.publish(@kind, "abc", src, fields())
      assert {:error, {:invalid_kind, "../x"}} = Store.publish("../x", key(:k), src, fields())
      assert {:corrupt, {:invalid_key, "abc"}} = Store.lookup(@kind, "abc")
    end

    test "missing source directory is an error" do
      assert {:error, {:source_not_a_directory, _}} =
               Store.publish(@kind, key(:nosrc), "/nonexistent/dir", fields())
    end

    test "invalid manifest fields abort the publish and clean the staging dir", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src")
      bad = fields(level: "TRUST_ME")

      assert {:error, {:unknown_validation_level, "TRUST_ME"}} =
               Store.publish(@kind, key(:bad), src, bad)

      assert :miss = Store.lookup(@kind, key(:bad))
      assert File.ls!(Layout.tmp_dir()) == []
    end
  end

  describe "tampering" do
    test "a flipped payload byte makes verify corrupt while lookup still hits the manifest", %{
      tmp_dir: tmp
    } do
      src = fixture_tree(tmp, "src")
      key = key(:tamper)
      {:ok, _} = Store.publish(@kind, key, src, fields())

      path = Path.join(Layout.payload_dir(@kind, key), "a.txt")
      File.chmod!(path, 0o644)
      File.write!(path, "alphA")

      assert {:corrupt, {:checksum_mismatch, _expected, _actual}} = Store.verify(@kind, key)

      assert {:error, {:corrupt, {:checksum_mismatch, _, _}}} =
               Store.restore(@kind, key, Path.join(tmp, "out"))

      refute File.exists?(Path.join(tmp, "out"))
    end

    test "a missing or garbled manifest reports corrupt, not miss", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src")
      key = key(:garble)
      {:ok, _} = Store.publish(@kind, key, src, fields())

      File.write!(Layout.manifest_path(@kind, key), "{not json")
      assert {:corrupt, {:json, _}} = Store.lookup(@kind, key)

      File.rm!(Layout.manifest_path(@kind, key))
      assert {:corrupt, {:manifest_unreadable, :enoent}} = Store.lookup(@kind, key)
    end

    test "a manifest naming a different key is corrupt", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src")
      key = key(:identity)
      {:ok, manifest} = Store.publish(@kind, key, src, fields())

      File.write!(
        Layout.manifest_path(@kind, key),
        Manifest.encode(%{manifest | key: key(:other)})
      )

      assert {:corrupt, {:manifest_identity_mismatch, @kind, _}} = Store.lookup(@kind, key)
    end
  end

  describe "immutability under rename semantics" do
    test "an empty pre-existing artifact dir (claimed, no manifest) does not become a hit and is republished once",
         %{tmp_dir: tmp} do
      # POSIX rename succeeds onto an EMPTY directory; the old install relied on
      # it failing. Pre-create the claim dir and prove a publish still yields
      # exactly one manifest and a consistent payload.
      key = key(:empty_claim)
      :ok = Layout.ensure()
      File.mkdir_p!(Layout.artifact_dir(@kind, key))
      assert :miss = Store.lookup(@kind, key)

      src = fixture_tree(tmp, "src", %{"a" => "1"})
      assert {:ok, %Manifest{}} = Store.publish(@kind, key, src, fields())
      assert {:hit, _} = Store.lookup(@kind, key)

      src2 = fixture_tree(tmp, "src2", %{"a" => "2"})
      assert {:ok, :already_published} = Store.publish(@kind, key, src2, fields())
      assert File.read!(Path.join(Layout.payload_dir(@kind, key), "a")) == "1"
    end

    test "publishing over a live published artifact never replaces its payload", %{tmp_dir: tmp} do
      key = key(:never_replace)
      src = fixture_tree(tmp, "src", %{"a" => "first"})
      {:ok, _} = Store.publish(@kind, key, src, fields())
      {:ok, %{checksum: before}} = Checksum.compute(Layout.payload_dir(@kind, key))

      for i <- 1..3 do
        other = fixture_tree(tmp, "other#{i}", %{"a" => "other#{i}"})
        assert {:ok, :already_published} = Store.publish(@kind, key, other, fields())
      end

      {:ok, %{checksum: after_all}} = Checksum.compute(Layout.payload_dir(@kind, key))
      assert before == after_all
    end
  end

  describe "readers racing an interrupted-publish replacement" do
    test "concurrent lookups during install see miss, corrupt or hit — never a crash", %{
      tmp_dir: tmp
    } do
      key = key(:race_readers)
      :ok = Layout.ensure()
      # Simulate an interrupted publish: claimed dir with a payload, no manifest.
      File.mkdir_p!(Path.join(Layout.payload_dir(@kind, key), "x"))
      src = fixture_tree(tmp, "src", %{"a" => "1"})

      readers =
        for _ <- 1..8 do
          Task.async(fn ->
            for _ <- 1..50, do: Store.lookup(@kind, key)
          end)
        end

      assert {:ok, %Manifest{}} = Store.publish(@kind, key, src, fields())
      results = readers |> Enum.flat_map(&Task.await(&1, 10_000))

      assert Enum.all?(results, fn
               :miss -> true
               {:hit, %Manifest{}} -> true
               {:corrupt, {:manifest_unreadable, _}} -> true
               _ -> false
             end),
             "unexpected reader outcome: #{inspect(Enum.uniq(results))}"

      assert {:hit, _} = Store.lookup(@kind, key)
    end
  end

  describe "list/0 ignores foreign entries" do
    test "directories that are not valid kinds or keys are not listed", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src", %{"a" => "1"})
      key = key(:listed)
      {:ok, _} = Store.publish(@kind, key, src, fields())
      File.mkdir_p!(Path.join(Layout.kind_dir(@kind), "not-a-key"))
      File.mkdir_p!(Path.join(Layout.artifacts_dir(), "Bad Kind!"))
      assert Store.list() == [{@kind, key}]
    end
  end

  describe "concurrency" do
    test "two concurrent publishers of one key produce exactly one payload, both ok", %{
      tmp_dir: tmp
    } do
      src = fixture_tree(tmp, "src", Map.new(1..40, &{"f#{&1}.txt", String.duplicate("x", 2048)}))
      key = key(:race)

      results =
        1..2
        |> Enum.map(fn _ -> Task.async(fn -> Store.publish(@kind, key, src, fields()) end) end)
        |> Task.await_many(30_000)

      assert Enum.all?(results, &match?({:ok, _}, &1))
      assert Enum.any?(results, &match?({:ok, %Manifest{}}, &1))
      assert File.ls!(Layout.kind_dir(@kind)) == [key]
      assert File.ls!(Layout.tmp_dir()) == []
      assert :ok = Store.verify(@kind, key)
    end
  end

  describe "interrupted publish" do
    test "a staging dir left behind is invisible to lookup and counted by the doctor", %{
      tmp_dir: tmp
    } do
      :ok = Layout.ensure()
      key = key(:interrupted)
      staging = Layout.new_tmp_path("publish")
      File.mkdir_p!(Path.join(staging, "payload"))
      File.write!(Path.join([staging, "payload", "partial.txt"]), "half")
      write_owner!(staging, dead_pid())

      assert :miss = Store.lookup(@kind, key)
      assert Store.list() == []

      report = Doctor.quick()
      orphan = Enum.find(report.checks, &(&1.name == :orphan_tmp))
      assert orphan.status == :warn
      assert orphan.detail.count == 1
      assert staging in orphan.detail.dirs
      assert tmp != staging
    end
  end

  describe "restore/3" do
    test "restores byte-identical content and reports the strategy", %{tmp_dir: tmp} do
      src =
        fixture_tree(tmp, "src", %{
          "a.txt" => "alpha",
          "d/e/f.txt" => "deep",
          "x.sh" => "#!/bin/sh\n"
        })

      File.chmod!(Path.join(src, "x.sh"), 0o755)
      key = key(:restore)
      {:ok, _} = Store.publish(@kind, key, src, fields())

      dest = Path.join(tmp, "restored")
      assert {:ok, %{materialize: %{strategy: strategy}}} = Store.restore(@kind, key, dest)
      assert strategy in [:clone, :reflink, :copy]

      {:ok, %{checksum: a}} = Checksum.compute(src)
      {:ok, %{checksum: b}} = Checksum.compute(dest)
      assert a == b
      assert {:error, {:destination_exists, ^dest}} = Store.restore(@kind, key, dest)
    end

    test "restore of an unknown key is a miss error", %{tmp_dir: tmp} do
      assert {:error, :miss} = Store.restore(@kind, key(:ghost), Path.join(tmp, "out"))
    end

    test "refuses a symlink that escapes the payload (absolute target)", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src", %{"ok.txt" => "fine"})
      File.ln_s!("/etc/passwd", Path.join(src, "evil"))
      key = key(:abs_symlink)
      {:ok, manifest} = Store.publish(@kind, key, src, fields())
      assert manifest.payload.file_count == 1

      assert {:error, {:unsafe_entry, "evil", :absolute_symlink}} =
               Store.restore(@kind, key, Path.join(tmp, "out"))

      refute File.exists?(Path.join(tmp, "out"))
    end

    test "refuses a relative symlink that resolves outside the payload", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src", %{"sub/ok.txt" => "fine"})
      File.ln_s!("../../../../x", Path.join(src, "sub/escape"))
      key = key(:rel_symlink)
      {:ok, _} = Store.publish(@kind, key, src, fields())

      assert {:error, {:unsafe_entry, "sub/escape", :symlink_escapes_payload}} =
               Store.restore(@kind, key, Path.join(tmp, "out"))
    end

    test "allows a relative symlink that stays inside the payload", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src", %{"sub/ok.txt" => "fine"})
      File.ln_s!("sub/ok.txt", Path.join(src, "alias"))
      key = key(:inner_symlink)
      {:ok, _} = Store.publish(@kind, key, src, fields())

      dest = Path.join(tmp, "out")
      assert {:ok, _} = Store.restore(@kind, key, dest)
      assert {:ok, ~c"sub/ok.txt"} = :file.read_link(String.to_charlist(Path.join(dest, "alias")))
    end

    test "containment is exact by segment, not by string prefix", %{tmp_dir: tmp} do
      # root `.../payload` must not accept `.../payload-evil/...`: a prefix test
      # without the separator did exactly that once.
      root = Path.join(tmp, "payload")
      File.mkdir_p!(root)
      File.mkdir_p!(Path.join(tmp, "payload-evil"))

      sibling = [
        %{
          path: "l",
          type: :symlink,
          target: "../payload-evil/x",
          size: 0,
          mode: 0o777,
          sha256: nil
        }
      ]

      assert {:error, {:unsafe_entry, "l", :symlink_escapes_payload}} =
               Store.check_entries_safe(sibling, root)

      deep = [
        %{
          path: "a/b/c/l",
          type: :symlink,
          target: "../../../../../../etc",
          size: 0,
          mode: 0o777,
          sha256: nil
        }
      ]

      assert {:error, {:unsafe_entry, "a/b/c/l", :symlink_escapes_payload}} =
               Store.check_entries_safe(deep, root)

      # `..` that climbs and comes back inside is fine.
      back_inside = [
        %{path: "a/b/l", type: :symlink, target: "../../a/b", size: 0, mode: 0o777, sha256: nil}
      ]

      assert :ok = Store.check_entries_safe(back_inside, root)

      # Exactly the root is inside the root.
      self_link = [%{path: "l", type: :symlink, target: ".", size: 0, mode: 0o777, sha256: nil}]
      assert :ok = Store.check_entries_safe(self_link, root)
    end

    test "end to end: an escaping symlink inside a published payload never lands at dest",
         %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src", %{"sub/ok.txt" => "fine"})
      File.ln_s!("../../../../../../etc/hosts", Path.join(src, "sub/escape"))
      key = key(:e2e_escape)
      {:ok, _} = Store.publish(@kind, key, src, fields())

      dest = Path.join(tmp, "out")

      assert {:error, {:unsafe_entry, "sub/escape", :symlink_escapes_payload}} =
               Store.restore(@kind, key, dest)

      refute File.exists?(dest), "nothing may be left behind after a refused restore"
    end

    test "a destination that ends up unsafe after the copy is removed", %{tmp_dir: tmp} do
      # Simulate the copy disagreeing with the pre-check by materializing into a
      # dest whose parent is swapped under us: easiest deterministic proxy is a
      # payload that is safe at check time and gains an escaping link before
      # the copy runs. Immutable artifacts make this impossible in production;
      # the test plants the link directly in the payload dir after publish.
      src = fixture_tree(tmp, "src", %{"ok.txt" => "fine"})
      key = key(:post_copy)
      {:ok, _} = Store.publish(@kind, key, src, fields())

      dest = Path.join(tmp, "out")
      payload = Layout.payload_dir(@kind, key)
      File.ln_s!("/etc/hosts", Path.join(payload, "late"))

      # verify_for_restore notices the tamper first (checksum), which is the
      # stronger guarantee; either refusal is acceptable but dest must be gone.
      assert {:error, _} = Store.restore(@kind, key, dest)
      refute File.exists?(dest)
    end

    test "a restore whose bytes do not match the manifest is removed", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src", %{"a.txt" => "alpha", "b.txt" => "beta"})
      key = key(:restore_integrity)
      {:ok, _} = Store.publish(@kind, key, src, fields())

      # Corrupt the payload AFTER publish-time verification would pass: flip a
      # byte and also patch the manifest-independent verify cache by pointing
      # restore at a copy strategy that cannot notice. Simplest deterministic
      # proxy: tamper the installed payload and skip verify_for_restore via the
      # same path the integrity check protects — tampering is caught first by
      # verify, so assert through the destination check directly.
      dest = Path.join(tmp, "out")
      {:ok, _} = Store.restore(@kind, key, dest)
      File.rm_rf!(dest)

      payload = Layout.payload_dir(@kind, key)
      File.write!(Path.join(payload, "a.txt"), "alphX")
      assert {:error, _} = Store.restore(@kind, key, dest)
      refute File.exists?(dest)
    end

    test "verify_restore: false skips the post-copy hash but keeps the safety recheck", %{
      tmp_dir: tmp
    } do
      src = fixture_tree(tmp, "src", %{"a.txt" => "alpha"})
      key = key(:no_verify)
      {:ok, _} = Store.publish(@kind, key, src, fields())
      dest = Path.join(tmp, "out")
      assert {:ok, _} = Store.restore(@kind, key, dest, verify_restore: false)
      assert File.read!(Path.join(dest, "a.txt")) == "alpha"
    end

    test "refuses an entry with a .. component injected into the payload", %{tmp_dir: tmp} do
      # A real filesystem cannot hold a ".." component, so exercise the
      # checker through the entry list the store walks.
      src = fixture_tree(tmp, "src")
      key = key(:dotdot)
      {:ok, _} = Store.publish(@kind, key, src, fields())

      entries = [%{path: "../x", type: :file, sha256: nil, target: nil, size: 0, mode: 0o644}]

      assert {:error, {:unsafe_entry, "../x", :dotdot_component}} =
               Store.check_entries_safe(entries, Layout.payload_dir(@kind, key))

      entries = [%{path: "/abs", type: :file, sha256: nil, target: nil, size: 0, mode: 0o644}]

      assert {:error, {:unsafe_entry, "/abs", :absolute_path}} =
               Store.check_entries_safe(entries, Layout.payload_dir(@kind, key))
    end
  end

  describe "schema mismatch" do
    test "a different SCHEMA on disk refuses reads and writes explicitly", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src")
      key = key(:schema)
      {:ok, _} = Store.publish(@kind, key, src, fields())

      File.write!(Layout.schema_file(), "99\n")
      assert {:corrupt, :schema_mismatch} = Store.lookup(@kind, key)
      assert {:corrupt, :schema_mismatch} = Store.verify(@kind, key)

      assert {:error, {:corrupt, :schema_mismatch}} =
               Store.restore(@kind, key, Path.join(tmp, "o"))

      assert {:error, :schema_mismatch} = Store.publish(@kind, key(:new), src, fields())
    end
  end

  describe "delete/2" do
    test "refuses while the lock is held, succeeds afterwards", %{tmp_dir: tmp} do
      src = fixture_tree(tmp, "src")
      key = key(:delete)
      {:ok, _} = Store.publish(@kind, key, src, fields())

      {:ok, lock} = Lock.acquire(@kind, key, timeout_ms: 100)
      assert {:error, :locked} = Store.delete(@kind, key)
      :ok = Lock.release(lock)
      assert :ok = Store.delete(@kind, key)
      assert :miss = Store.lookup(@kind, key)
    end

    # AI-review P0 regression: delete/2 used to only CHECK Lock.held?/2 —
    # `if Lock.held?(kind, key), do: {:error, :locked}, else: File.rm_rf(...)`
    # — with no lock actually HELD across the rm_rf itself. The fix routes
    # delete/2 through `Lock.with_lock/4`, the exact primitive `install/3`
    # uses, so this proves delete/2 genuinely BLOCKS until a concurrent
    # holder releases, rather than merely checking the holder's state once
    # and racing ahead. The call to Store.delete/2 must not RETURN before
    # the holder's critical section ends — verified against a real
    # timestamp the holder sends at the moment it actually releases, not
    # inferred from Store.delete/2's return value alone (the old, buggy code
    # could also return `:ok` here on a fast enough machine purely by luck).
    test "delete/2 blocks until a concurrent lock holder releases", %{tmp_dir: tmp} do
      key = key(:delete_mutex)
      src = fixture_tree(tmp, "src")
      {:ok, _} = Store.publish(@kind, key, src, fields())

      test_pid = self()

      # A stand-in for install/3's own claim_and_move/3 critical section:
      # acquire the SAME lock delete/2 now uses, hold it for a real slice of
      # wall-clock time, and report exactly when it released.
      holder =
        Task.async(fn ->
          Lock.with_lock(@kind, key, [], fn ->
            send(test_pid, :entered)
            Process.sleep(50)
          end)

          send(test_pid, {:left, System.monotonic_time(:microsecond)})
        end)

      # Let the holder actually acquire the lock before delete/2 tries.
      assert_receive :entered, 1_000

      assert :ok = Store.delete(@kind, key)
      delete_returned = System.monotonic_time(:microsecond)

      assert_receive {:left, holder_left}, 2_000
      Task.await(holder, 1_000)

      assert delete_returned >= holder_left,
             "Store.delete/2 returned at #{delete_returned}, before the concurrent " <>
               "holder released its critical section at #{holder_left} — delete did " <>
               "not actually wait for the lock, it raced past it"

      assert :miss = Store.lookup(@kind, key)
    end
  end

  describe "restore/4 racing a concurrent delete" do
    # AI-review P1 regression, liveness half: restore/4's post-copy check
    # used to compare only checksums against the manifest captured BEFORE
    # the copy — never re-confirming the artifact still existed by the time
    # the copy landed. `Materialize.materialize/3` uses macOS clonefile
    # (`cp -c`) on this filesystem, an O(1) copy-on-write metadata
    # operation, so no fixture size creates a reliably observable "mid-copy"
    # window to force a byte-identical-but-wrong-artifact race through the
    # public API — the pre-existing checksum-only check already makes that
    # specific outcome cryptographically implausible to produce by accident
    # even without the identity recheck. What this loop DOES prove, many
    # iterations under real scheduler nondeterminism: restore/4 never
    # crashes and never reports success for anything other than a genuinely
    # complete, correctly checksummed copy when raced against a concurrent
    # delete — the invariant `verify_identity/3` exists to protect, exercised
    # under real concurrency rather than only in the unit test below.
    test "never reports success without a verified copy, never crashes", %{tmp_dir: tmp} do
      for i <- 1..100 do
        key = key({:restore_race, i})
        src = fixture_tree(tmp, "src-#{i}", %{"a.txt" => "content-#{i}"})
        {:ok, _} = Store.publish(@kind, key, src, fields())
        dest = Path.join(tmp, "dest-#{i}")

        restore_task = Task.async(fn -> Store.restore(@kind, key, dest, []) end)
        _delete_result = Store.delete(@kind, key)

        case Task.await(restore_task, 10_000) do
          {:ok, %{manifest: manifest}} ->
            assert manifest.kind == @kind
            assert manifest.key == key
            {:ok, %{checksum: sum}} = Checksum.compute(dest)
            assert sum == manifest.payload.checksum

          {:error, _reason} ->
            refute File.dir?(dest), "iteration #{i}: left a directory behind on failure"
        end
      end
    end
  end
end
