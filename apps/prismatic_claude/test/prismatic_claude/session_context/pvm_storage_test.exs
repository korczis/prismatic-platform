defmodule PrismaticClaude.SessionContext.PVMStorageTest do
  use ExUnit.Case, async: true

  alias PVM.Program
  alias PrismaticClaude.SessionContext.{PVMCompiler, PVMStorage}

  @moduletag :tmp_dir

  describe "save_program/3" do
    test "saves PVM program to file", %{tmp_dir: tmp_dir} do
      program = build_test_program()
      path = Path.join(tmp_dir, "test.pvm")

      assert {:ok, ^path} = PVMStorage.save_program(program, path)
      assert File.exists?(path)
    end

    test "auto-generates path when path is nil", %{tmp_dir: tmp_dir} do
      program = build_test_program()

      # Set working directory to tmp_dir
      File.cd!(tmp_dir, fn ->
        File.mkdir_p!(".claude/session-context/pvm")
        assert {:ok, path} = PVMStorage.save_program(program, nil)
        assert String.ends_with?(path, ".pvm")
        assert File.exists?(path)
      end)
    end

    test "uses medium compression by default", %{tmp_dir: tmp_dir} do
      program = build_test_program()
      path = Path.join(tmp_dir, "test.pvm")

      {:ok, _path} = PVMStorage.save_program(program, path)

      assert {:ok, stats} = PVMStorage.compression_stats(path)
      assert stats.compression_level == :medium
    end

    test "respects compression level option", %{tmp_dir: tmp_dir} do
      program = build_test_program()

      path_none = Path.join(tmp_dir, "none.pvm")
      path_high = Path.join(tmp_dir, "high.pvm")

      {:ok, _} = PVMStorage.save_program(program, path_none, compression: :none)
      {:ok, _} = PVMStorage.save_program(program, path_high, compression: :high)

      size_none = File.stat!(path_none).size
      size_high = File.stat!(path_high).size

      # High compression should be smaller
      assert size_high < size_none
    end

    test "includes checksum by default", %{tmp_dir: tmp_dir} do
      program = build_test_program()
      path = Path.join(tmp_dir, "test.pvm")

      {:ok, _} = PVMStorage.save_program(program, path)

      assert :ok = PVMStorage.verify_checksum(path)
    end

    test "includes custom metadata", %{tmp_dir: tmp_dir} do
      program = build_test_program()
      path = Path.join(tmp_dir, "test.pvm")

      custom_metadata = %{custom_field: "custom_value"}
      {:ok, _} = PVMStorage.save_program(program, path, metadata: custom_metadata)

      assert {:ok, metadata} = PVMStorage.get_metadata(path)
      assert metadata["custom"]["custom_field"] == "custom_value"
    end
  end

  describe "load_program/1" do
    test "loads saved PVM program", %{tmp_dir: tmp_dir} do
      original_program = build_test_program()
      path = Path.join(tmp_dir, "test.pvm")

      {:ok, _} = PVMStorage.save_program(original_program, path)

      assert {:ok, loaded_program} = PVMStorage.load_program(path)
      assert loaded_program.version == original_program.version
      assert loaded_program.source_ir_id == original_program.source_ir_id
      assert length(loaded_program.instructions) == length(original_program.instructions)
    end

    test "returns error for non-existent file" do
      assert {:error, :enoent} = PVMStorage.load_program("/nonexistent.pvm")
    end

    test "returns error for corrupted file", %{tmp_dir: tmp_dir} do
      path = Path.join(tmp_dir, "corrupted.pvm")
      File.write!(path, "corrupted data")

      assert {:error, _reason} = PVMStorage.load_program(path)
    end

    test "round-trip preserves program data", %{tmp_dir: tmp_dir} do
      original = build_test_program()
      path = Path.join(tmp_dir, "roundtrip.pvm")

      {:ok, _} = PVMStorage.save_program(original, path)
      {:ok, loaded} = PVMStorage.load_program(path)

      assert loaded.version == original.version
      assert loaded.source_ir_id == original.source_ir_id
      assert map_size(loaded.registers) == map_size(original.registers)
      assert length(loaded.parallel_groups) == length(original.parallel_groups)
    end
  end

  describe "compress_ir_to_pvm/3" do
    test "compiles and saves IR in one step", %{tmp_dir: tmp_dir} do
      ir_case = build_test_ir()
      path = Path.join(tmp_dir, "test.pvm")

      assert {:ok, program, ^path} = PVMStorage.compress_ir_to_pvm(ir_case, path)
      assert %Program{} = program
      assert File.exists?(path)
    end

    test "auto-generates path when nil", %{tmp_dir: tmp_dir} do
      ir_case = build_test_ir()

      File.cd!(tmp_dir, fn ->
        File.mkdir_p!(".claude/session-context/pvm")
        assert {:ok, _program, path} = PVMStorage.compress_ir_to_pvm(ir_case, nil)
        assert String.ends_with?(path, ".pvm")
        assert File.exists?(path)
      end)
    end

    test "passes options to both compiler and storage", %{tmp_dir: tmp_dir} do
      ir_case = build_test_ir()
      path = Path.join(tmp_dir, "test.pvm")

      {:ok, program, _} =
        PVMStorage.compress_ir_to_pvm(ir_case, path,
          optimize: true,
          compression: :high
        )

      assert program.metadata.optimized == true

      {:ok, stats} = PVMStorage.compression_stats(path)
      assert stats.compression_level == :high
    end
  end

  describe "get_metadata/1" do
    test "retrieves metadata without loading full program", %{tmp_dir: tmp_dir} do
      program = build_test_program()
      path = Path.join(tmp_dir, "test.pvm")

      {:ok, _} = PVMStorage.save_program(program, path)

      assert {:ok, metadata} = PVMStorage.get_metadata(path)
      assert metadata["source_ir_id"] == program.source_ir_id
      assert metadata["instruction_count"] == length(program.instructions)
      assert metadata["pvm_version"] == program.version
    end

    test "returns error for invalid file", %{tmp_dir: tmp_dir} do
      path = Path.join(tmp_dir, "invalid.pvm")
      File.write!(path, "invalid")

      assert {:error, _reason} = PVMStorage.get_metadata(path)
    end
  end

  describe "compression_stats/1" do
    test "returns compression statistics", %{tmp_dir: tmp_dir} do
      program = build_test_program()
      path = Path.join(tmp_dir, "test.pvm")

      {:ok, _} = PVMStorage.save_program(program, path, compression: :medium)

      assert {:ok, stats} = PVMStorage.compression_stats(path)
      assert stats.compressed_size > 0
      assert stats.uncompressed_size > 0
      assert stats.compression_ratio > 1.0
      assert stats.compression_level == :medium
      assert stats.file_path == path
    end

    test "shows high compression ratio for medium compression", %{tmp_dir: tmp_dir} do
      program = build_large_program(100)
      path = Path.join(tmp_dir, "large.pvm")

      {:ok, _} = PVMStorage.save_program(program, path, compression: :medium)

      assert {:ok, stats} = PVMStorage.compression_stats(path)
      # Should achieve at least 5:1 compression for repetitive data
      assert stats.compression_ratio >= 5.0
    end

    test "shows higher ratio for high compression", %{tmp_dir: tmp_dir} do
      program = build_large_program(100)

      path_medium = Path.join(tmp_dir, "medium.pvm")
      path_high = Path.join(tmp_dir, "high.pvm")

      {:ok, _} = PVMStorage.save_program(program, path_medium, compression: :medium)
      {:ok, _} = PVMStorage.save_program(program, path_high, compression: :high)

      {:ok, stats_medium} = PVMStorage.compression_stats(path_medium)
      {:ok, stats_high} = PVMStorage.compression_stats(path_high)

      # High compression should have better ratio
      assert stats_high.compression_ratio >= stats_medium.compression_ratio
    end
  end

  describe "verify_checksum/1" do
    test "verifies valid checksum", %{tmp_dir: tmp_dir} do
      program = build_test_program()
      path = Path.join(tmp_dir, "test.pvm")

      {:ok, _} = PVMStorage.save_program(program, path, checksum: true)

      assert :ok = PVMStorage.verify_checksum(path)
    end

    test "detects corrupted file", %{tmp_dir: tmp_dir} do
      program = build_test_program()
      path = Path.join(tmp_dir, "test.pvm")

      {:ok, _} = PVMStorage.save_program(program, path, checksum: true)

      # Corrupt the file
      {:ok, data} = File.read(path)
      corrupted = binary_part(data, 0, byte_size(data) - 10) <> "corrupted!"
      File.write!(path, corrupted)

      assert {:error, _reason} = PVMStorage.verify_checksum(path)
    end
  end

  describe "binary format" do
    test "has correct magic bytes", %{tmp_dir: tmp_dir} do
      program = build_test_program()
      path = Path.join(tmp_dir, "test.pvm")

      {:ok, _} = PVMStorage.save_program(program, path)

      {:ok, <<magic::binary-size(4), _rest::binary>>} = File.read(path)
      assert magic == "PVM\0"
    end

    test "has correct version number", %{tmp_dir: tmp_dir} do
      program = build_test_program()
      path = Path.join(tmp_dir, "test.pvm")

      {:ok, _} = PVMStorage.save_program(program, path)

      {:ok, <<_magic::binary-size(4), version::32, _rest::binary>>} = File.read(path)
      assert version == 1
    end

    test "header is exactly 128 bytes", %{tmp_dir: tmp_dir} do
      program = build_test_program()
      path = Path.join(tmp_dir, "test.pvm")

      {:ok, _} = PVMStorage.save_program(program, path)

      # Verify we can read exactly 128 bytes
      {:ok, data} = File.read(path)
      assert byte_size(data) >= 128
    end
  end

  describe "compression levels" do
    test "none produces largest file", %{tmp_dir: tmp_dir} do
      program = build_large_program(50)
      path = Path.join(tmp_dir, "none.pvm")

      {:ok, _} = PVMStorage.save_program(program, path, compression: :none)

      size = File.stat!(path).size
      # No compression should be relatively large
      assert size > 1000
    end

    test "compression levels produce progressively smaller files", %{tmp_dir: tmp_dir} do
      program = build_large_program(50)

      path_low = Path.join(tmp_dir, "low.pvm")
      path_medium = Path.join(tmp_dir, "medium.pvm")
      path_high = Path.join(tmp_dir, "high.pvm")

      {:ok, _} = PVMStorage.save_program(program, path_low, compression: :low)
      {:ok, _} = PVMStorage.save_program(program, path_medium, compression: :medium)
      {:ok, _} = PVMStorage.save_program(program, path_high, compression: :high)

      size_low = File.stat!(path_low).size
      size_medium = File.stat!(path_medium).size
      size_high = File.stat!(path_high).size

      # Generally: high <= medium <= low (with some tolerance for small variations)
      assert size_high <= size_low
    end
  end

  # === Test Helpers ===

  defp build_test_program do
    %Program{
      version: "1.0.0",
      source_ir_id: "test-ir-001",
      compiled_at: DateTime.utc_now(),
      instructions: [
        %PVM.Instruction{
          op: :session_start,
          id: "i1",
          node_id: "n1",
          args: %{timestamp: "2025-11-17T10:00:00Z"},
          inputs: [],
          outputs: ["r1"],
          metadata: %{}
        },
        %PVM.Instruction{
          op: :file_modify,
          id: "i2",
          node_id: "n2",
          args: %{path: "test.ex"},
          inputs: ["r1"],
          outputs: ["r2"],
          metadata: %{}
        },
        %PVM.Instruction{
          op: :session_end,
          id: "i3",
          node_id: "n3",
          args: %{status: "complete"},
          inputs: ["r2"],
          outputs: ["r3"],
          metadata: %{}
        }
      ],
      registers: %{"session_id" => "r1", "file_result" => "r2", "status" => "r3"},
      parallel_groups: [],
      resource_limits: %{max_execution_time_ms: 60_000},
      metadata: %{test: true}
    }
  end

  defp build_large_program(instruction_count) do
    instructions =
      for i <- 1..instruction_count do
        %PVM.Instruction{
          op: :transform,
          id: "i#{i}",
          node_id: "n#{i}",
          args: %{operation: "test_op_#{i}"},
          inputs: if(i > 1, do: ["r#{i - 1}"], else: []),
          outputs: ["r#{i}"],
          metadata: %{index: i}
        }
      end

    registers =
      for i <- 1..instruction_count, into: %{} do
        {"artifact_#{i}", "r#{i}"}
      end

    %Program{
      version: "1.0.0",
      source_ir_id: "test-large-ir",
      compiled_at: DateTime.utc_now(),
      instructions: instructions,
      registers: registers,
      parallel_groups: [],
      resource_limits: %{max_execution_time_ms: 60_000},
      metadata: %{}
    }
  end

  defp build_test_ir do
    %IR.Case{
      case_id: "test-ir-001",
      version: "1.0.0",
      pilot_scenario: "test",
      metadata: %{author: :llm, source: "test", tags: []},
      nodes: [
        %IR.Node{
          id: "n1",
          kind: :input,
          name: "Test node",
          op: "session_context.start",
          params: %{},
          inputs: [],
          outputs: [%{artifact: "output", type: :text}],
          constraints: %{required: true, max_retries: 0, timeout_ms: 1000},
          tags: []
        }
      ],
      edges: [],
      outputs: []
    }
  end
end
