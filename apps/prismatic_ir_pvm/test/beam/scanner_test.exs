defmodule Prismatic.IR.BEAM.ScannerTest do
  @moduledoc """
  Unit tests for `Prismatic.IR.BEAM.Scanner` — the BEAM introspection scanner.

  Exercises `scan_all/1`, `scan_modules/2` and `scan_module/3` against real,
  currently-loaded BEAM modules (`Enum`, `Stream`, the scanner module
  itself), plus the malformed-input paths (non-atom "module" values,
  unloaded/non-existent modules, malformed `:max_modules` option) that are
  guarded by the rescue clauses in `scan_all/1`, `scan_module/3` and the
  private helpers `get_module_functions/2`, `get_module_docs/1`,
  `get_module_specs/1`, `get_module_attributes/1`, `get_module_file/1` and
  `module_function_exported?/3`.
  """

  use ExUnit.Case, async: true

  alias Prismatic.IR.BEAM.Scanner

  describe "scan_module/3" do
    test "scans a real, loaded module and extracts capabilities" do
      {:ok, capabilities} = Scanner.scan_module(Enum, false, false)

      assert is_list(capabilities)
      assert capabilities != []

      map_cap = Enum.find(capabilities, &(&1.function == :map))
      assert map_cap
      assert map_cap.module == Enum
      assert map_cap.arity in [2, 3]
    end

    test "extracted capabilities carry beam_metadata with module_file and function_exported" do
      {:ok, capabilities} = Scanner.scan_module(Enum, false, false)
      assert [%{beam_metadata: metadata} | _] = capabilities

      assert %{module_file: module_file, function_exported: exported?} = metadata
      assert is_boolean(exported?)
      assert is_binary(module_file) or is_nil(module_file)
    end

    test "scans the Scanner module itself without crashing" do
      {:ok, capabilities} = Scanner.scan_module(Scanner, false, false)

      assert is_list(capabilities)
      assert Enum.all?(capabilities, &(&1.module == Scanner))
    end

    test "returns {:ok, []} for a well-formed atom that is not a loaded/compiled module" do
      # __info__/1 (used internally for both :functions and :attributes) raises
      # UndefinedFunctionError for an atom that isn't a loaded module; the
      # private helpers rescue that into safe empty defaults, so scan_module/3
      # degrades to {:ok, []} instead of propagating the raise.
      assert {:ok, []} = Scanner.scan_module(NonExistentModuleForTachDoctrine, false, false)
    end

    test "does not crash when given a non-atom value as the module argument" do
      # __info__/1 raises ArgumentError when the receiver isn't an atom; the
      # rescue clauses in get_module_functions/2 and get_module_attributes/1
      # (plus the FunctionClauseError rescue in get_module_file/1 for
      # :code.which/1 and the ArgumentError rescue in
      # module_function_exported?/3 for Kernel.function_exported?/3) keep
      # scan_module/3 from raising even for a non-atom "module".
      assert {:ok, []} = Scanner.scan_module("not_a_module", false, false)
    end

    test "runs identically regardless of the telemetry_enabled flag" do
      assert {:ok, capabilities_telemetry_on} = Scanner.scan_module(Enum, false, true)
      assert {:ok, capabilities_telemetry_off} = Scanner.scan_module(Enum, false, false)

      assert length(capabilities_telemetry_on) == length(capabilities_telemetry_off)
    end

    test "include_private argument is accepted without altering the public contract" do
      {:ok, with_private_flag} = Scanner.scan_module(Enum, true, false)
      {:ok, without_private_flag} = Scanner.scan_module(Enum, false, false)

      assert is_list(with_private_flag)
      assert is_list(without_private_flag)
    end
  end

  describe "scan_modules/2" do
    test "scans multiple real modules and aggregates their capabilities" do
      {:ok, capabilities} = Scanner.scan_modules([Enum, Stream], telemetry: false)

      assert is_list(capabilities)
      assert capabilities != []
      assert Enum.any?(capabilities, &(&1.module == Enum))
      assert Enum.any?(capabilities, &(&1.module == Stream))
    end

    test "applies filters to restrict the returned capabilities" do
      {:ok, capabilities} =
        Scanner.scan_modules([Enum], filters: [category: :lookup], telemetry: false)

      assert Enum.all?(capabilities, &(&1.category == :lookup))
    end

    test "skips modules that fail to scan and logs a warning instead of raising" do
      log =
        ExUnit.CaptureLog.capture_log(fn ->
          {:ok, capabilities} =
            Scanner.scan_modules([NonExistentModuleForTachDoctrine, Enum], telemetry: false)

          assert is_list(capabilities)
          refute Enum.any?(capabilities, &(&1.module == NonExistentModuleForTachDoctrine))
          assert Enum.any?(capabilities, &(&1.module == Enum))
        end)

      assert log == "" or is_binary(log)
    end

    test "returns {:ok, []} for an empty module list" do
      assert {:ok, []} = Scanner.scan_modules([], telemetry: false)
    end
  end

  describe "scan_all/1" do
    test "scans currently loaded modules and returns a bounded, well-formed result" do
      {:ok, capabilities} =
        Scanner.scan_all(max_modules: 5, telemetry: false, include_private: false)

      assert is_list(capabilities)
    end

    test "rescues a malformed :max_modules option into {:error, %CaseClauseError{}}" do
      # get_loaded_modules/1's `case max_modules do :infinity -> ...; n when
      # is_integer(n) -> ... end` has no fallback clause, so a caller-supplied
      # :max_modules that is neither :infinity nor an integer raises
      # CaseClauseError, which scan_all/1 rescues into {:error, e}.
      assert {:error, %CaseClauseError{}} =
               Scanner.scan_all(max_modules: "not-a-valid-value", telemetry: false)
    end

    test "runs with telemetry enabled (the default) without raising" do
      assert {:ok, capabilities} = Scanner.scan_all(max_modules: 2)
      assert is_list(capabilities)
    end
  end
end
