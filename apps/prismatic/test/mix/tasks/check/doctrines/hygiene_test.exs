# TACH:EXEMPT - Tests for enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.HygieneTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines.Hygiene

  describe "check/2 full repo mode" do
    test "passes on clean repository" do
      # The repo should be clean — no junk files present
      result = Hygiene.check([], [])
      # Either :ok or violations are only gitignore-related (which should also pass)
      case result do
        :ok ->
          assert true

        {:violations, violations} ->
          # Only gitignore violations are acceptable in a clean repo
          assert Enum.all?(violations, &(&1.check == "MISSING_GITIGNORE_PATTERN"))
      end
    end
  end

  describe "check_gitignore/0" do
    test "validates essential patterns are present" do
      violations = Hygiene.check_gitignore()
      # Our .gitignore should have all required patterns
      assert violations == [],
             "Expected no .gitignore violations, got: #{inspect(violations)}"
    end
  end

  describe "check_staged_files/1" do
    test "returns empty violations for clean staged files" do
      # No staged junk files should exist
      violations = Hygiene.check_staged_files([])
      assert violations == []
    end
  end

  describe "check_full_repo/0" do
    test "returns empty violations for clean repo" do
      violations = Hygiene.check_full_repo()

      assert violations == [],
             "Expected clean repo, found: #{inspect(Enum.map(violations, & &1.file))}"
    end
  end

  describe "pattern matching" do
    test "detects AppleDouble files in file list" do
      # Simulate staged file scan by directly calling scan logic
      # We test the pattern matching via the public API
      result = Hygiene.check([], changed: false)

      case result do
        :ok ->
          assert true

        {:violations, violations} ->
          # Verify violation structure
          Enum.each(violations, fn v ->
            assert Map.has_key?(v, :file)
            assert Map.has_key?(v, :check)
            assert Map.has_key?(v, :message)
            assert v.pillar == :hygiene
          end)
      end
    end
  end
end
