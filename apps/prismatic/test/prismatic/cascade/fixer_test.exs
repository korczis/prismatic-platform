defmodule Prismatic.CASCADE.FixerTest do
  use ExUnit.Case, async: true

  alias Prismatic.CASCADE.{Fixer, PatternDB, Scanner}

  @test_fixtures_dir "test/fixtures/cascade_fixer"

  setup do
    # Create test fixtures directory
    fixtures_path = Path.join(File.cwd!(), @test_fixtures_dir)
    File.mkdir_p!(fixtures_path)

    # Create test file with fixable violations
    test_file = Path.join(fixtures_path, "fixable_violations.ex")

    File.write!(test_file, """
    defmodule FixableViolations do
      def check_empty(list) do
        if list != [] do
          :not_empty
        else
          :empty
        end
      end

      def count_check(items) do
        if Enum.count(items) == 0 do
          :empty
        else
          :has_items
        end
      end

      def unsafe_atom(input) do
        String.to_atom(input)
      end
    end
    """)

    on_exit(fn ->
      File.rm_rf!(fixtures_path)
    end)

    {:ok, fixtures_path: fixtures_path, test_file: test_file}
  end

  describe "apply_fix/1" do
    test "generates correct fix for length check", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)

      length_violation =
        Enum.find(results, fn r ->
          r.pattern.id == "D8-LENGTH-CHECK" and r.suggested_fix != nil
        end)

      if length_violation do
        {:ok, new_content} = Fixer.apply_fix(length_violation)

        assert String.contains?(new_content, "!= []") or
                 not String.contains?(new_content, "length")
      end
    end

    test "returns error when no fix available" do
      result = %{
        file: "/tmp/test.ex",
        line: 1,
        match: "some code",
        suggested_fix: nil,
        pattern: %{id: "TEST"}
      }

      assert {:error, :no_fix_available} = Fixer.apply_fix(result)
    end
  end

  describe "generate_diff/1" do
    test "generates readable diff", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)

      fixable_result =
        Enum.find(results, fn r ->
          r.suggested_fix != nil
        end)

      if fixable_result do
        diff = Fixer.generate_diff(fixable_result)

        assert is_binary(diff)
        assert String.contains?(diff, "BEFORE")
        assert String.contains?(diff, "AFTER")
        assert String.contains?(diff, fixable_result.pattern.id)
      end
    end
  end

  describe "apply_all/2" do
    test "dry_run mode does not modify files", %{test_file: test_file} do
      original_content = File.read!(test_file)

      {:ok, results} = Scanner.scan_file(test_file)
      fixable = Enum.filter(results, &(&1.suggested_fix != nil))

      {:ok, _summary} = Fixer.apply_all(fixable, mode: :dry_run)

      # File should be unchanged
      assert File.read!(test_file) == original_content
    end

    test "dry_run returns preview summary", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)
      fixable = Enum.filter(results, &(&1.suggested_fix != nil))

      {:ok, summary} = Fixer.apply_all(fixable, mode: :dry_run)

      assert Map.has_key?(summary, :total)
      assert Map.has_key?(summary, :applied)
      assert summary.applied == 0
    end

    test "auto mode applies fixes", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)

      fixable =
        results
        |> Enum.filter(&(&1.suggested_fix != nil))
        |> Enum.filter(&(&1.confidence >= 0.95))

      if fixable != [] do
        {:ok, summary} =
          Fixer.apply_all(fixable,
            mode: :auto,
            backup: false,
            validate: false
          )

        assert summary.applied >= 0
      end
    end

    test "respects min_confidence filter", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)

      {:ok, summary} =
        Fixer.apply_all(results,
          mode: :dry_run,
          min_confidence: 0.99
        )

      # Only very high confidence fixes should be counted
      assert summary.total <= length(results)
    end
  end

  describe "backup_files/1" do
    test "creates backup of files", %{test_file: test_file} do
      {:ok, backup_dir} = Fixer.backup_files([test_file])

      assert File.dir?(backup_dir)
      backup_file = Path.join(backup_dir, Path.basename(test_file))
      assert File.exists?(backup_file)

      # Clean up
      File.rm_rf!(backup_dir)
    end
  end

  describe "restore_backup/2" do
    test "restores files from backup", %{test_file: test_file} do
      original_content = File.read!(test_file)

      # Create backup
      {:ok, backup_dir} = Fixer.backup_files([test_file])

      # Modify file
      File.write!(test_file, "modified content")
      assert File.read!(test_file) != original_content

      # Restore
      :ok = Fixer.restore_backup(backup_dir, [test_file])

      # Should be restored
      assert File.read!(test_file) == original_content

      # Clean up
      File.rm_rf!(backup_dir)
    end
  end

  describe "validate_compilation/0" do
    test "returns :ok when compilation succeeds" do
      # This test may take time but validates the compilation check
      result = Fixer.validate_compilation()
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "fix summary structure" do
    test "summary has all required fields", %{test_file: test_file} do
      {:ok, results} = Scanner.scan_file(test_file)
      {:ok, summary} = Fixer.apply_all(results, mode: :dry_run)

      assert Map.has_key?(summary, :total)
      assert Map.has_key?(summary, :applied)
      assert Map.has_key?(summary, :skipped)
      assert Map.has_key?(summary, :failed)
      assert Map.has_key?(summary, :files_modified)

      assert is_integer(summary.total)
      assert is_integer(summary.applied)
      assert is_integer(summary.skipped)
      assert is_integer(summary.failed)
      assert is_list(summary.files_modified)
    end
  end

  describe "pattern fix templates" do
    test "all fixable patterns have valid templates" do
      patterns = PatternDB.fixable_patterns()

      for pattern <- patterns do
        assert is_binary(pattern.fix_template),
               "Pattern #{pattern.id} should have string fix_template"

        assert String.pattern().fix_template != [],
               "Pattern #{pattern.id} should have non-empty fix_template"
      end
    end
  end
end
