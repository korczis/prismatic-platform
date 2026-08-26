defmodule Prismatic.Dev.Bench.RecordTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Bench.Record

  doctest Record

  # Canned darwin tooling: every command the record may ask for.
  defp fake_cmd("sysctl", ["-n", "hw.memsize"]), do: {"25769803776\n", 0}

  defp fake_cmd("diskutil", ["info", "/"]),
    do: {"   Device Node: /dev/disk3s1s1\n   File System Personality: APFS\n", 0}

  defp fake_cmd("uptime", []),
    do: {"20:12  up 12:42, 4 users, load averages: 5.42 8.90 10.08\n", 0}

  defp fake_cmd("stat", _), do: {"apfs\n", 0}
  defp fake_cmd(_, _), do: {"", 127}

  describe "new/1" do
    test "fills toolchain, machine, load and timestamp from injected commands" do
      record = Record.new(%{scenario: "C", repo_sha: "abc", cmd: &fake_cmd/2})

      assert record.schema == "prismatic.dev.bench-run/1"
      assert record.scenario == "C"
      assert record.repo_sha == "abc"
      assert record.base_sha == nil
      assert record.cache_state == :unknown
      assert record.toolchain.elixir_version == System.version()
      assert record.machine.cpu_count == System.schedulers_online()
      assert record.machine.arch == to_string(:erlang.system_info(:system_architecture))
      assert {:ok, _, 0} = DateTime.from_iso8601(record.started_at)

      case :os.type() do
        {:unix, :darwin} ->
          assert record.machine.mem_class == "24g"
          assert record.machine.fs_type == "apfs"
          assert record.load_1m == 5.42

        _ ->
          assert is_binary(record.machine.mem_class)
      end
    end

    test "caller-supplied fields override the defaults" do
      phase = Record.phase("compile", duration_ms: 10, exit_status: 0, modules_compiled: 1)

      record =
        Record.new(%{
          scenario: "B",
          repo_sha: "abc",
          base_sha: "def",
          cache_state: :hit,
          artifact_key: "k",
          duration_ms: 12,
          phases: [phase],
          exit_status: 0,
          cmd: &fake_cmd/2
        })

      assert record.cache_state == :hit
      assert record.artifact_key == "k"
      assert record.phases == [phase]
      assert record.duration_ms == 12
    end
  end

  describe "encode/1 and decode/1" do
    test "round-trips through JSON with string keys" do
      record =
        Record.new(%{
          scenario: "J",
          repo_sha: "abc",
          cache_state: :warm,
          phases: [Record.phase("compile", exit_status: 0, modules_compiled: 0)],
          assertion: %{pass: true, message: "ok"},
          cmd: &fake_cmd/2
        })

      json = Record.encode(record)
      assert {:ok, decoded} = Record.decode(json)
      assert decoded["schema"] == "prismatic.dev.bench-run/1"
      assert decoded["cache_state"] == "warm"

      assert [%{"name" => "compile", "modules_compiled" => 0, "nodes_executed" => []}] =
               decoded["phases"]

      assert decoded["assertion"] == %{"pass" => true, "message" => "ok"}
      assert decoded["machine"]["cpu_count"] == System.schedulers_online()
    end

    test "rejects documents of another schema" do
      assert {:error, _} = Record.decode(~s({"schema":"other/1"}))
      assert {:error, _} = Record.decode("not json")
    end

    test "never serialises environment variables" do
      System.put_env("PRISMATIC_BENCH_SECRET_PROBE", "do-not-leak")
      on_exit(fn -> System.delete_env("PRISMATIC_BENCH_SECRET_PROBE") end)

      json = Record.new(%{scenario: "B", repo_sha: "abc", cmd: &fake_cmd/2}) |> Record.encode()
      refute json =~ "do-not-leak"
      refute json =~ "PRISMATIC_BENCH_SECRET_PROBE"
    end
  end

  describe "machine facts" do
    test "fs_type falls back to mount on darwin when diskutil fails" do
      cmd = fn
        "diskutil", _ -> {"", 1}
        "mount", [] -> {"/dev/disk3s1s1 on / (apfs, sealed, local, read-only, journaled)\n", 0}
      end

      assert Record.fs_type(cmd, :darwin) == "apfs"
    end

    test "fs_type on linux uses stat" do
      assert Record.fs_type(fn "stat", _ -> {"ext4\n", 0} end, :linux) == "ext4"
      assert Record.fs_type(fn "stat", _ -> {"", 1} end, :linux) == "unknown"
    end

    test "unknown os yields unknown classes" do
      assert Record.fs_type(&fake_cmd/2, :freebsd) == "unknown"
      assert Record.mem_class(&fake_cmd/2, :freebsd) == "unknown"
    end

    test "load_1m is nil when uptime is unavailable" do
      assert Record.load_1m(fn _, _ -> {"", 127} end) == nil
    end
  end
end
