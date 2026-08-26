defmodule Prismatic.Dev.Cache.LockTest do
  use Prismatic.Dev.CacheCase, async: false

  alias Prismatic.Dev.Cache.{Layout, Lock}

  @kind "beam-build-seed"

  setup do
    :ok = Layout.ensure()
    :ok
  end

  test "acquire creates a key-scoped dir with an owner record; release removes it" do
    key = key(:lock1)
    assert {:ok, lock} = Lock.acquire(@kind, key, timeout_ms: 100)
    assert lock.dir == Layout.lock_dir(@kind, key)
    assert {:ok, owner} = Lock.read_owner(lock.dir)
    assert owner.pid == System.pid()
    assert owner.host == Lock.this_host()
    assert owner.key == key
    assert {:held, _} = Lock.status(@kind, key)

    :ok = Lock.release(lock)
    assert :free = Lock.status(@kind, key)
    refute File.exists?(lock.dir)
  end

  test "locks are per key — a second key is never blocked by the first" do
    {:ok, a} = Lock.acquire(@kind, key(:a), timeout_ms: 100)
    assert {:ok, b} = Lock.acquire(@kind, key(:b), timeout_ms: 100)
    Lock.release(a)
    Lock.release(b)
  end

  test "a held lock with a live owner (this VM) times out instead of being taken over" do
    key = key(:held)
    {:ok, lock} = Lock.acquire(@kind, key, timeout_ms: 100)

    started = System.monotonic_time(:millisecond)
    assert {:error, :timeout} = Lock.acquire(@kind, key, timeout_ms: 150)
    assert System.monotonic_time(:millisecond) - started >= 150
    assert File.exists?(lock.dir)
    Lock.release(lock)
  end

  test "no takeover while the owner OS process is alive" do
    key = key(:alive)
    {pid, close} = spawn_sleeper()
    on_exit(close)

    dir = Layout.lock_dir(@kind, key)
    write_owner!(dir, pid)
    assert Lock.pid_alive?(pid)

    assert {:error, :timeout} = Lock.acquire(@kind, key, timeout_ms: 120)
    assert {:held, %{pid: ^pid}} = Lock.status(@kind, key)
  end

  test "stale takeover when the owner pid on this host is dead" do
    key = key(:dead)
    dir = Layout.lock_dir(@kind, key)
    dead = dead_pid()
    write_owner!(dir, dead)
    refute Lock.pid_alive?(dead)
    assert {:stale, %{pid: ^dead}} = Lock.status(@kind, key)

    assert {:ok, lock} = Lock.acquire(@kind, key, timeout_ms: 100)
    assert {:ok, %{pid: mine}} = Lock.read_owner(lock.dir)
    assert mine == System.pid()
    Lock.release(lock)
  end

  test "a dead pid on ANOTHER host is never treated as stale (cannot verify)" do
    key = key(:remote)
    write_owner!(Layout.lock_dir(@kind, key), dead_pid(), "some-other-host")
    assert {:held, %{host: "some-other-host"}} = Lock.status(@kind, key)
    assert {:error, :timeout} = Lock.acquire(@kind, key, timeout_ms: 60)
  end

  test "age alone never justifies takeover unless force_stale_after_ms is given" do
    key = key(:old)
    {pid, close} = spawn_sleeper()
    on_exit(close)
    dir = Layout.lock_dir(@kind, key)
    File.mkdir_p!(dir)

    old =
      %{
        pid: pid,
        host: Lock.this_host(),
        started_at: DateTime.to_iso8601(DateTime.add(DateTime.utc_now(), -3600, :second)),
        key: key
      }

    File.write!(Path.join(dir, "owner.json"), JSON.encode!(old))

    assert {:error, :timeout} = Lock.acquire(@kind, key, timeout_ms: 60)
    assert {:ok, lock} = Lock.acquire(@kind, key, timeout_ms: 60, force_stale_after_ms: 60_000)
    Lock.release(lock)
  end

  test "with_lock releases on success and on raise" do
    key = key(:with)
    assert {:ok, 42} = Lock.with_lock(@kind, key, [timeout_ms: 100], fn -> 42 end)
    assert :free = Lock.status(@kind, key)

    assert_raise RuntimeError, fn ->
      Lock.with_lock(@kind, key, [timeout_ms: 100], fn -> raise "boom" end)
    end

    assert :free = Lock.status(@kind, key)
  end

  test "invalid refs are rejected" do
    assert {:error, {:invalid_key, "nope"}} = Lock.acquire(@kind, "nope")
    assert {:error, {:invalid_kind, "Bad Kind"}} = Lock.acquire("Bad Kind", key(:x))
  end

  test "pid_alive? rejects non-numeric input without shelling out" do
    refute Lock.pid_alive?("1; rm -rf /")
    refute Lock.pid_alive?("")
  end

  test "held_for_gc?/2: cross-host owners go stale after a day, same-host by pid only", %{
    tmp_dir: _tmp
  } do
    key = key(:gc_cross_host)
    dir = Layout.lock_dir(@kind, key)
    File.mkdir_p!(dir)

    write = fn host, started_at ->
      File.write!(
        Path.join(dir, "owner.json"),
        JSON.encode!(%{pid: "999999", host: host, started_at: started_at, key: key})
      )
    end

    fresh = DateTime.to_iso8601(DateTime.utc_now())
    old = DateTime.to_iso8601(DateTime.add(DateTime.utc_now(), -2 * 24 * 3600, :second))

    write.("decommissioned-host", fresh)
    assert Lock.held?(@kind, key), "status/2 cannot probe another host: held"
    assert Lock.held_for_gc?(@kind, key), "a fresh cross-host lock still pins"

    write.("decommissioned-host", old)
    assert Lock.held?(@kind, key), "status/2 is unchanged by age"
    refute Lock.held_for_gc?(@kind, key), "GC may treat a day-old cross-host owner as stale"

    write.(Lock.this_host(), old)
    refute Lock.held_for_gc?(@kind, key), "same host, dead pid: stale regardless of age"
    File.rm_rf!(dir)
  end
end
