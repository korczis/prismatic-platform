# TACH:EXEMPT - Testing enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Ast.AstEnforcerTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines.Ast.AstEnforcer

  @moduledoc """
  Tests for AST-based doctrine enforcement engine.
  Covers ZERO, PERF, and SEAL doctrine detection via AST walking,
  suppression comments, multi-file parallel checking, and doctrine filtering.
  """

  describe "check_file/1 - ZERO doctrine" do
    test "detects String.to_atom violation" do
      source = ~S"""
      defmodule TestMod do
        def bad(x), do: String.to_atom(x)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file)

      assert violations != []
      assert hd(violations).violation_type == :string_to_atom
      assert hd(violations).doctrine == :zero
      assert hd(violations).pillar == :zero
      assert is_binary(hd(violations).message)

      File.rm!(file)
    end

    test "does NOT flag String.to_existing_atom" do
      source = ~S"""
      defmodule TestMod do
        def good(x), do: String.to_existing_atom(x)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file)
      atom_violations = Enum.filter(violations, &(&1.violation_type == :string_to_atom))
      assert atom_violations == []
      File.rm!(file)
    end

    test "detects bare rescue with underscore" do
      source = ~S"""
      defmodule TestMod do
        def bad do
          something()
        rescue
          _ -> :error
        end
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file)

      assert violations != []
      assert Enum.any?(violations, &(&1.violation_type == :bare_rescue))

      File.rm!(file)
    end

    test "detects bare rescue with named variable (no in clause)" do
      source = ~S"""
      defmodule TestMod do
        def bad do
          something()
        rescue
          e -> {:error, e}
        end
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file)

      assert Enum.any?(violations, &(&1.violation_type == :bare_rescue))

      File.rm!(file)
    end

    test "detects bare rescue in function definition (implicit try)" do
      source = ~S"""
      defmodule TestMod do
        def bad do
          something()
        rescue
          _ -> :error
        end
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file)

      assert Enum.any?(violations, &(&1.violation_type == :bare_rescue))

      File.rm!(file)
    end

    test "does NOT flag specific rescue with in clause" do
      source = ~S"""
      defmodule TestMod do
        def good do
          something()
        rescue
          e in [RuntimeError] -> {:error, e}
        end
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:zero])
      rescue_violations = Enum.filter(violations, &(&1.violation_type == :bare_rescue))
      assert rescue_violations == []
      File.rm!(file)
    end

    test "detects Process.sleep" do
      source = ~S"""
      defmodule TestMod do
        def bad, do: Process.sleep(100)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file)

      assert Enum.any?(violations, &(&1.violation_type == :process_sleep))

      File.rm!(file)
    end

    test "detects unsafe binary_to_term without :safe option" do
      source = ~S"""
      defmodule TestMod do
        def bad(data), do: :erlang.binary_to_term(data)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file)

      assert Enum.any?(violations, &(&1.violation_type == :unsafe_binary_to_term))

      File.rm!(file)
    end

    test "does NOT flag safe binary_to_term with [:safe]" do
      source = ~S"""
      defmodule TestMod do
        def good(data), do: :erlang.binary_to_term(data, [:safe])
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:zero])
      binary_violations = Enum.filter(violations, &(&1.violation_type == :unsafe_binary_to_term))
      assert binary_violations == []
      File.rm!(file)
    end
  end

  describe "check_file/1 - PERF doctrine" do
    # The fixtures in this file deliberately contain `length(list) == 0` and
    # `length(list) > 0`: those are the patterns PerfChecker detects. A regex
    # sweep (fefa8e980b, Credo ExpensiveEmptyEnumCheck) rewrote them inside
    # these source strings to `Enum.empty?/1`, which the checker correctly does
    # not flag. Every PERF assertion below then failed. Keep them as written.
    test "detects length(list) == 0" do
      source = ~S"""
      defmodule TestMod do
        def bad(list), do: length(list) == 0
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:perf])

      assert Enum.any?(violations, &(&1.violation_type == :length_comparison))
      v = Enum.find(violations, &(&1.violation_type == :length_comparison))
      assert v.doctrine == :perf
      assert v.pillar == :perf

      File.rm!(file)
    end

    test "detects length(list) > 0" do
      source = ~S"""
      defmodule TestMod do
        def bad(list), do: length(list) > 0
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:perf])

      assert Enum.any?(violations, &(&1.violation_type == :length_comparison))

      File.rm!(file)
    end

    test "does NOT flag direct emptiness pattern check (list == [])" do
      # Per CLAUDE.md doctrine: `list == []` is the GOOD O(1) pattern;
      # `length(list) == 0` is the O(n) anti-pattern.
      source = ~S"""
      defmodule TestMod do
        def good(list) do
          if list == [], do: :empty, else: :not_empty
        end
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:perf])
      length_violations = Enum.filter(violations, &(&1.violation_type == :length_comparison))
      assert length_violations == []
      File.rm!(file)
    end

    test "detects a Repo call inside Enum.map" do
      assert n_plus_one_count(~S"""
             defmodule TestMod do
               def names(ids), do: Enum.map(ids, fn id -> Repo.get(User, id) end)
             end
             """) == 1
    end

    test "a later same-named call on another module does not hide the Repo call" do
      # The walk used to reset its result on every non-Repo get/one/all call, so
      # the trailing Map.get erased the Repo.get it had already seen.
      assert n_plus_one_count(~S"""
             defmodule TestMod do
               def names(ids) do
                 Enum.map(ids, fn id -> Repo.get(User, id) |> Map.get(:name) end)
               end
             end
             """) == 1
    end

    test "does not flag Enum.map whose body has no Repo call" do
      assert n_plus_one_count(~S"""
             defmodule TestMod do
               def names(ids, users), do: Enum.map(ids, fn id -> Map.get(users, id) end)
             end
             """) == 0
    end
  end

  # The checker's doc example pins the detected pattern; without this line the
  # example is never executed and can drift (see the fefa8e980b note above).
  doctest Mix.Tasks.Check.Doctrines.Ast.PerfChecker

  describe "check_file/1 - SEAL doctrine" do
    test "detects Code.eval_string with dynamic arg" do
      source = ~S"""
      defmodule TestMod do
        def bad(code), do: Code.eval_string(code)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:seal])

      assert Enum.any?(violations, &(&1.violation_type == :code_execution))
      v = Enum.find(violations, &(&1.violation_type == :code_execution))
      assert v.doctrine == :seal

      File.rm!(file)
    end

    test "does NOT flag Code.eval_string with literal string" do
      source = ~S"""
      defmodule TestMod do
        def safe, do: Code.eval_string("1 + 1")
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:seal])
      eval_violations = Enum.filter(violations, &(&1.violation_type == :code_execution))
      assert eval_violations == []
      File.rm!(file)
    end

    test "detects Code.eval_quoted with dynamic arg" do
      source = ~S"""
      defmodule TestMod do
        def bad(ast), do: Code.eval_quoted(ast)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:seal])

      assert Enum.any?(violations, &(&1.violation_type == :code_execution))

      File.rm!(file)
    end

    test "detects hardcoded secret in variable assignment" do
      source = ~S"""
      defmodule TestMod do
        def bad do
          api_key = "***REMOVED***"
          api_key
        end
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:seal])

      assert Enum.any?(violations, &(&1.violation_type == :hardcoded_secret))

      File.rm!(file)
    end

    test "does NOT flag non-secret variable assignments" do
      source = ~S"""
      defmodule TestMod do
        def good do
          name = "hello world test value"
          name
        end
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:seal])
      secret_violations = Enum.filter(violations, &(&1.violation_type == :hardcoded_secret))
      assert secret_violations == []
      File.rm!(file)
    end
  end

  describe "check_file/1 - clean files and edge cases" do
    test "clean file returns no violations" do
      source = ~S"""
      defmodule CleanModule do
        def safe(x), do: String.to_existing_atom(x)

        def guarded(list) do
          if list == [], do: :empty, else: :not_empty
        end
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file)
      assert violations == []
      File.rm!(file)
    end

    test "returns empty for non-existent file" do
      {:ok, violations} = AstEnforcer.check_file("/nonexistent/path/#{:rand.uniform(999_999)}.ex")
      assert violations == []
    end

    test "returns empty for file with syntax errors" do
      file = write_tmp("defmodule Bad do def end")
      {:ok, violations} = AstEnforcer.check_file(file)
      assert violations == []
      File.rm!(file)
    end

    test "violation struct contains required fields" do
      source = ~S"""
      defmodule TestMod do
        def bad(x), do: String.to_atom(x)
      end
      """

      file = write_tmp(source)
      {:ok, [v | _]} = AstEnforcer.check_file(file)

      assert is_binary(v.file)
      assert is_integer(v.line) and v.line > 0
      assert is_atom(v.doctrine)
      assert is_atom(v.violation_type)
      assert is_binary(v.message)
      assert is_atom(v.pillar)

      File.rm!(file)
    end
  end

  describe "suppression comments" do
    test "respects ZERO:EXEMPT file-level suppression" do
      source = """
      # ZERO:EXEMPT
      defmodule TestMod do
        def bad(x), do: String.to_atom(x)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:zero])
      assert violations == []
      File.rm!(file)
    end

    test "respects PERF:EXEMPT file-level suppression" do
      source = """
      # PERF:EXEMPT
      defmodule TestMod do
        def bad(list), do: length(list) == 0
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:perf])
      assert violations == []
      File.rm!(file)
    end

    test "respects SEAL:EXEMPT file-level suppression" do
      source = """
      # SEAL:EXEMPT
      defmodule TestMod do
        def bad(code), do: Code.eval_string(code)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:seal])
      assert violations == []
      File.rm!(file)
    end

    test "respects inline ZERO:OK suppression" do
      source = """
      defmodule TestMod do
        # ZERO:OK
        def allowed(x), do: String.to_atom(x)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:zero])
      assert violations == []
      File.rm!(file)
    end

    test "file-level exemption only applies to that doctrine" do
      source = """
      # ZERO:EXEMPT
      defmodule TestMod do
        def bad_zero(x), do: String.to_atom(x)
        def bad_perf(list), do: length(list) == 0
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file)

      # ZERO violations suppressed, PERF violations should remain
      zero_violations = Enum.filter(violations, &(&1.doctrine == :zero))
      perf_violations = Enum.filter(violations, &(&1.doctrine == :perf))
      assert zero_violations == []
      assert perf_violations != []

      File.rm!(file)
    end
  end

  describe "documented marker aliases" do
    # These two fixtures use an explicit `try`, which is the case their names
    # describe: the marker sits on the line above `try do`, and the checker
    # reports a `try` at the `try` line, so the marker covers it. The 2026-05-07
    # PreferImplicitTry sweep (1e3e0d77e7) rewrote the fixture text into an
    # implicit-try body. There the violation is reported on the `def` line, ABOVE
    # the marker, so the tests could not pass. Each also runs the same source
    # with the marker replaced by a plain comment: without that control, an
    # empty result would pass whether the marker suppressed anything or not.
    test "ZERO:RESCUE_OK suppresses bare_rescue on the next line" do
      source = """
      defmodule TestMod do
        def boundary do
          # ZERO:RESCUE_OK
          try do
            something()
          rescue
            _ -> :error
          end
        end
      end
      """

      assert bare_rescues(source) == []

      unmarked = String.replace(source, "# ZERO:RESCUE_OK", "# plain comment")
      assert [%{line: 4}] = bare_rescues(unmarked)
    end

    test "ZERO:BARE_RESCUE_OK suppresses bare_rescue when placed before try" do
      source = """
      defmodule TestMod do
        def boundary do
          # ZERO:BARE_RESCUE_OK
          try do
            something()
          rescue
            _ -> :error
          end
        end
      end
      """

      assert bare_rescues(source) == []

      unmarked = String.replace(source, "# ZERO:BARE_RESCUE_OK", "# plain comment")
      assert [%{line: 4}] = bare_rescues(unmarked)
    end

    test "ZERO:TO_ATOM_OK suppresses string_to_atom" do
      source = """
      defmodule TestMod do
        # ZERO:TO_ATOM_OK
        def cast(x), do: String.to_atom(x)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:zero])
      atoms = Enum.filter(violations, &(&1.violation_type == :string_to_atom))
      assert atoms == []
      File.rm!(file)
    end

    test "SEAL:HARDCODED_OK suppresses hardcoded_secret" do
      source = """
      defmodule TestMod do
        def fixture do
          # SEAL:HARDCODED_OK
          api_key = "***REMOVED***"
          api_key
        end
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:seal])
      secrets = Enum.filter(violations, &(&1.violation_type == :hardcoded_secret))
      assert secrets == []
      File.rm!(file)
    end

    test "SEAL:CODE_EVAL_OK suppresses code_execution" do
      source = """
      defmodule TestMod do
        # SEAL:CODE_EVAL_OK
        def run(code), do: Code.eval_string(code)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:seal])
      evals = Enum.filter(violations, &(&1.violation_type == :code_execution))
      assert evals == []
      File.rm!(file)
    end

    test "PERF:LENGTH_OK suppresses length_comparison" do
      # The actual violation is `length(list) == 0` (O(n) anti-pattern);
      # `list == []` is the doctrine-approved O(1) check, so using it here
      # would make the test pass vacuously.
      source = """
      defmodule TestMod do
        # PERF:LENGTH_OK
        def empty?(list), do: length(list) == 0
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:perf])
      lens = Enum.filter(violations, &(&1.violation_type == :length_comparison))
      assert lens == []
      File.rm!(file)
    end

    test "unknown marker tag is ignored without crashing" do
      source = """
      defmodule TestMod do
        # ZERO:THIS_TAG_DOES_NOT_EXIST_ANYWHERE_xyz_999
        def bad(x), do: String.to_atom(x)
      end
      """

      file = write_tmp(source)
      # Must not raise, must still detect the violation
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:zero])
      assert Enum.any?(violations, &(&1.violation_type == :string_to_atom))
      File.rm!(file)
    end

    test "marker only suppresses on its own line and the next line" do
      source = """
      defmodule TestMod do
        # ZERO:RESCUE_OK
        def fenced do
          x()
        rescue
          _ -> :ok
        end

        def unfenced do
          y()
        rescue
          _ -> :ok
        end
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:zero])
      bare = Enum.filter(violations, &(&1.violation_type == :bare_rescue))
      # Second function is far from the marker — must still be flagged
      assert bare != []
      File.rm!(file)
    end
  end

  describe "check_files/1" do
    test "checks multiple files in parallel" do
      source1 = ~S"""
      defmodule Mod1 do
        def bad(x), do: String.to_atom(x)
      end
      """

      source2 = ~S"""
      defmodule Mod2 do
        def bad(list), do: length(list) == 0
      end
      """

      f1 = write_tmp(source1)
      f2 = write_tmp(source2)

      violations = AstEnforcer.check_files([f1, f2])
      assert length(violations) >= 2

      files_with_violations = Enum.map(violations, & &1.file) |> Enum.uniq()
      assert f1 in files_with_violations
      assert f2 in files_with_violations

      File.rm!(f1)
      File.rm!(f2)
    end

    test "returns empty list for empty file list" do
      assert AstEnforcer.check_files([]) == []
    end

    test "handles mix of clean and dirty files" do
      clean = ~S"""
      defmodule Clean do
        def ok, do: :ok
      end
      """

      dirty = ~S"""
      defmodule Dirty do
        def bad(x), do: String.to_atom(x)
      end
      """

      f1 = write_tmp(clean)
      f2 = write_tmp(dirty)

      violations = AstEnforcer.check_files([f1, f2])
      assert violations != []
      assert Enum.all?(violations, &(&1.file == f2))

      File.rm!(f1)
      File.rm!(f2)
    end

    test "passes options through to check_file" do
      source = ~S"""
      defmodule TestMod do
        def bad_zero(x), do: String.to_atom(x)
        def bad_perf(list), do: length(list) == 0
      end
      """

      file = write_tmp(source)

      zero_only = AstEnforcer.check_files([file], doctrines: [:zero])
      assert Enum.all?(zero_only, &(&1.doctrine == :zero))

      perf_only = AstEnforcer.check_files([file], doctrines: [:perf])
      assert Enum.all?(perf_only, &(&1.doctrine == :perf))

      File.rm!(file)
    end
  end

  describe "doctrine filtering" do
    test "only checks requested doctrines" do
      source = ~S"""
      defmodule TestMod do
        def bad_zero(x), do: String.to_atom(x)
        def bad_perf(list), do: length(list) == 0
        def bad_seal(code), do: Code.eval_string(code)
      end
      """

      file = write_tmp(source)

      {:ok, zero_only} = AstEnforcer.check_file(file, doctrines: [:zero])
      {:ok, perf_only} = AstEnforcer.check_file(file, doctrines: [:perf])
      {:ok, seal_only} = AstEnforcer.check_file(file, doctrines: [:seal])

      assert Enum.all?(zero_only, &(&1.doctrine == :zero))
      assert Enum.all?(perf_only, &(&1.doctrine == :perf))
      assert Enum.all?(seal_only, &(&1.doctrine == :seal))

      File.rm!(file)
    end

    test "defaults to all doctrines when none specified" do
      source = ~S"""
      defmodule TestMod do
        def bad_zero(x), do: String.to_atom(x)
        def bad_perf(list), do: length(list) == 0
        def bad_seal(code), do: Code.eval_string(code)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file)

      doctrines_found = violations |> Enum.map(& &1.doctrine) |> Enum.uniq() |> Enum.sort()
      assert :zero in doctrines_found
      assert :perf in doctrines_found
      assert :seal in doctrines_found

      File.rm!(file)
    end
  end

  describe "multiple violations in single file" do
    test "detects all violations across doctrines" do
      source = ~S"""
      defmodule BadModule do
        def atom_bad(x), do: String.to_atom(x)
        def sleep_bad, do: Process.sleep(100)
        def length_bad(list), do: length(list) == 0
        def eval_bad(code), do: Code.eval_string(code)
      end
      """

      file = write_tmp(source)
      {:ok, violations} = AstEnforcer.check_file(file)

      types = Enum.map(violations, & &1.violation_type)
      assert :string_to_atom in types
      assert :process_sleep in types
      assert :length_comparison in types
      assert :code_execution in types

      File.rm!(file)
    end
  end

  defp bare_rescues(source) do
    file = write_tmp(source)
    {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:zero])
    File.rm!(file)
    Enum.filter(violations, &(&1.violation_type == :bare_rescue))
  end

  defp n_plus_one_count(source) do
    file = write_tmp(source)
    {:ok, violations} = AstEnforcer.check_file(file, doctrines: [:perf])
    File.rm!(file)
    Enum.count(violations, &(&1.violation_type == :n_plus_one))
  end

  defp write_tmp(content) do
    path = Path.join(System.tmp_dir!(), "ast_test_#{:rand.uniform(999_999)}.ex")
    File.write!(path, content)
    path
  end
end
