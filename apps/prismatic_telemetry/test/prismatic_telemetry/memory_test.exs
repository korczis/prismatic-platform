defmodule PrismaticTelemetry.MemoryTest do
  @moduledoc """
  Smoke + structural tests for `PrismaticTelemetry.Memory`.

  Verifies the snapshot map shape, JSON serializability, and threshold
  warning behavior. Avoids asserting on absolute numbers — those depend
  on the BEAM under test.
  """
  use ExUnit.Case, async: false

  alias PrismaticTelemetry.Memory

  describe "snapshot/1" do
    test "returns a map with all expected top-level keys" do
      snap = Memory.snapshot(emit_telemetry: false, top_n: 5)

      assert %{
               timestamp: %DateTime{},
               node: _,
               memory: %{} = mem,
               processes: %{count: pc, top_by_memory: tm, top_by_queue: tq, top_by_binary: tb},
               ets: %{count: ec, top_by_memory: em, top_by_size: es},
               ports: %{count: _},
               atoms: %{count: _, limit: _, ratio: _},
               warnings: warnings
             } = snap

      assert is_integer(pc) and pc > 0
      assert is_integer(ec) and ec >= 0
      assert is_list(tm) and is_list(tq) and is_list(tb)
      assert is_list(em) and is_list(es)
      assert is_list(warnings)
      assert Map.has_key?(mem, :total)
    end

    test "respects top_n option" do
      snap = Memory.snapshot(emit_telemetry: false, top_n: 3)
      assert length(snap.processes.top_by_memory) <= 3
      assert length(snap.ets.top_by_memory) <= 3
    end

    test "atoms.ratio is between 0 and 1" do
      snap = Memory.snapshot(emit_telemetry: false, top_n: 5)
      assert snap.atoms.ratio >= 0.0 and snap.atoms.ratio <= 1.0
    end

    test "raises threshold warning when configured low" do
      snap =
        Memory.snapshot(
          emit_telemetry: false,
          top_n: 5,
          process_memory_warn_bytes: 1,
          queue_warn_len: 0,
          ets_warn_bytes: 1,
          binary_warn_bytes: 1
        )

      assert is_list(snap.warnings)
      assert length(snap.warnings) >= 1
    end
  end

  describe "to_json_safe/1 + write_json/2" do
    test "snapshot is JSON-encodable" do
      snap = Memory.snapshot(emit_telemetry: false, top_n: 5)
      json = Memory.to_json_safe(snap)
      encoded = Jason.encode!(json)
      assert is_binary(encoded)
      decoded = Jason.decode!(encoded)
      assert is_map(decoded)
      assert Map.has_key?(decoded, "memory")
      assert Map.has_key?(decoded, "processes")
      assert Map.has_key?(decoded, "ets")
    end

    test "write_json/2 writes file under given dir" do
      snap = Memory.snapshot(emit_telemetry: false, top_n: 3)
      dir = Path.join(System.tmp_dir!(), "prismatic-memory-test-#{:erlang.unique_integer([:positive])}")
      on_exit(fn -> File.rm_rf!(dir) end)

      assert {:ok, path} = Memory.write_json(snap, dir: dir)
      assert File.exists?(path)
      assert {:ok, contents} = File.read(path)
      assert {:ok, _} = Jason.decode(contents)
    end
  end

  describe "format_text/1" do
    test "produces non-empty string with key headers" do
      snap = Memory.snapshot(emit_telemetry: false, top_n: 3)
      out = IO.iodata_to_binary(Memory.format_text(snap))
      assert String.contains?(out, "BEAM Memory Snapshot")
      assert String.contains?(out, ":erlang.memory")
      assert String.contains?(out, "Top processes by memory")
      assert String.contains?(out, "Top ETS tables by memory")
    end
  end

  describe "telemetry emission" do
    test "emits [:prismatic, :memory, :snapshot] when enabled" do
      ref = make_ref()
      test_pid = self()
      handler_id = {:test, ref}

      :telemetry.attach(
        handler_id,
        [:prismatic, :memory, :snapshot],
        fn event, measurements, metadata, _config ->
          send(test_pid, {ref, event, measurements, metadata})
        end,
        nil
      )

      _ = Memory.snapshot(top_n: 3)

      assert_receive {^ref, [:prismatic, :memory, :snapshot], measurements, metadata}, 1_000
      assert is_map(measurements)
      assert Map.has_key?(measurements, :total)
      assert Map.has_key?(metadata, :node)

      :telemetry.detach(handler_id)
    end
  end

  describe "gc_all/0" do
    test "returns non-negative count of GC'd processes" do
      assert Memory.gc_all() >= 0
    end
  end
end
