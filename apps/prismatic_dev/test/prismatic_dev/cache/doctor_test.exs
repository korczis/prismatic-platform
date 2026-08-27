defmodule Prismatic.Dev.Cache.DoctorTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Prismatic.Dev.Cache.{Doctor, Layout, Store}

  @kind "beam-build-seed"

  defp check(report, name), do: Enum.find(report.checks, &(&1.name == name))

  test "quick on a healthy root is ok and reports every check", %{tmp_dir: tmp} do
    {:ok, _} = Store.publish(@kind, key(:ok), fixture_tree(tmp, "src"), fields())
    report = Doctor.quick()

    assert report.status == :ok

    assert Enum.map(report.checks, & &1.name) == [
             :root_exists,
             :schema,
             :writable,
             :free_space,
             :stale_locks,
             :orphan_tmp,
             :manifests
           ]

    assert check(report, :manifests).detail == %{total: 1, sampled: 1, bad: []}
    assert is_integer(check(report, :free_space).detail.free_kib)
  end

  test "quick on a missing root fails root and schema checks" do
    report = Doctor.quick()
    assert report.status == :fail
    assert check(report, :root_exists).status == :fail
    assert check(report, :schema).detail == :no_root
  end

  test "schema mismatch is a failing check" do
    :ok = Layout.ensure()
    File.write!(Layout.schema_file(), "7\n")
    assert %{status: :fail} = report = Doctor.quick()
    assert check(report, :schema).detail == :schema_mismatch
  end

  test "deep adds full verification and flags tampered payloads", %{tmp_dir: tmp} do
    k = key(:deep)
    {:ok, _} = Store.publish(@kind, k, fixture_tree(tmp, "src"), fields())
    assert %{status: :ok} = Doctor.deep()

    File.write!(Path.join(Layout.payload_dir(@kind, k), "a.txt"), "changed")
    report = Doctor.deep()
    assert report.status == :fail

    assert [%{key: ^k, result: {:corrupt, {:checksum_mismatch, _, _}}}] =
             check(report, :verify_all).detail.bad
  end

  test "repair removes only dead-owner locks and orphans, quarantines corrupt artifacts", %{
    tmp_dir: tmp
  } do
    good = key(:good)
    bad = key(:bad)
    {:ok, _} = Store.publish(@kind, good, fixture_tree(tmp, "g"), fields())
    {:ok, _} = Store.publish(@kind, bad, fixture_tree(tmp, "b"), fields())
    File.write!(Path.join(Layout.payload_dir(@kind, bad), "a.txt"), "tampered")

    {pid, close} = spawn_sleeper()
    on_exit(close)

    dead_lock = Layout.lock_dir(@kind, key(:dead_lock))
    live_lock = Layout.lock_dir(@kind, key(:live_lock))
    dead_tmp = Path.join(Layout.tmp_dir(), "publish-dead")
    live_tmp = Path.join(Layout.tmp_dir(), "publish-live")
    write_owner!(dead_lock, dead_pid())
    write_owner!(live_lock, pid)
    write_owner!(dead_tmp, dead_pid())
    write_owner!(live_tmp, pid)

    outcome = Doctor.repair()

    assert outcome.stale_locks_removed == [dead_lock]
    assert outcome.orphan_tmp_removed == [dead_tmp]
    assert [%{key: ^bad, to: to}] = outcome.quarantined
    assert to == Path.join(Layout.tmp_dir(), "quarantine-#{bad}")
    assert File.dir?(to)

    refute File.exists?(dead_lock)
    assert File.exists?(live_lock)
    refute File.exists?(dead_tmp)
    assert File.exists?(live_tmp)
    assert {:hit, _} = Store.lookup(@kind, good)
    assert :miss = Store.lookup(@kind, bad)

    # The quarantine dir has no owner record, so it is reported as an orphan
    # (and would only be removed by a later repair past the grace period).
    assert to in check(outcome.report, :orphan_tmp).detail.dirs
  end
end
