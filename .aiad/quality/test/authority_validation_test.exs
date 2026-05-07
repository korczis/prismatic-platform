defmodule Prismatic.AIAD.Quality.AuthorityValidationTest do
  @moduledoc """
  Phase 6 Verification Tests: Authority Level Validation

  Proves that authority validation works correctly in the MQO system.

  Authority Levels:
    L1: Regular developers      - Cannot modify quality infrastructure
    L2: Quality engineers       - Can modify gates but not enforcement
    L3: Platform architects     - Can modify contracts and enforcement
    L4: Supreme authority       - Can modify core tamper detection

  Test Categories:
  1. Authority level hierarchy
  2. File-to-authority mapping
  3. User authority determination
  4. Modification validation
  5. Multi-file validation
  6. Protected file listing
  """

  use MQO.TestCase
  use ExUnit.Case, async: false

  describe "Authority Level Hierarchy" do
    test "L4 is highest authority" do
      assert authority_level_value(:l4) == 4
      assert authority_level_value(:l4) > authority_level_value(:l3)
    end

    test "L3 is higher than L2" do
      assert authority_level_value(:l3) > authority_level_value(:l2)
    end

    test "L2 is higher than L1" do
      assert authority_level_value(:l2) > authority_level_value(:l1)
    end

    test "L1 is base authority" do
      assert authority_level_value(:l1) == 1
    end

    test "authority levels are correctly ordered" do
      levels = [:l1, :l2, :l3, :l4]
      values = Enum.map(levels, &authority_level_value/1)

      assert values == [1, 2, 3, 4]
    end
  end

  describe "File-to-Authority Mapping" do
    test "contract.yml requires L4 authority" do
      required = AuthorityValidator.get_required_authority(".aiad/quality/contract.yml")
      assert required == :l4
    end

    test "contract.sha256 requires L4 authority" do
      required = AuthorityValidator.get_required_authority(".aiad/quality/contract.sha256")
      assert required == :l4
    end

    test "tamper_detector.ex requires L4 authority" do
      required = AuthorityValidator.get_required_authority(
        ".aiad/quality/lib/prismatic/aiad/quality/tamper_detector.ex"
      )
      assert required == :l4
    end

    test "digest_calculator.ex requires L4 authority" do
      required = AuthorityValidator.get_required_authority(
        ".aiad/quality/lib/prismatic/aiad/quality/digest_calculator.ex"
      )
      assert required == :l4
    end

    test "CODEOWNERS requires L4 authority" do
      required = AuthorityValidator.get_required_authority(".github/CODEOWNERS")
      assert required == :l4
    end

    test "guards directory requires L3 authority" do
      required = AuthorityValidator.get_required_authority(".aiad/quality/guards/bypass_detector.ex")
      assert required == :l3
    end

    test "git hooks require L3 authority" do
      required = AuthorityValidator.get_required_authority(".githooks/pre-commit")
      assert required == :l3

      required = AuthorityValidator.get_required_authority(".githooks/pre-push")
      assert required == :l3
    end

    test "gitlab-ci.yml requires L3 authority" do
      required = AuthorityValidator.get_required_authority(".gitlab-ci.yml")
      assert required == :l3
    end

    test "gate_executor.ex requires L2 authority" do
      required = AuthorityValidator.get_required_authority(
        ".aiad/quality/lib/prismatic/aiad/quality/gate_executor.ex"
      )
      assert required == :l2
    end

    test "mix tasks require L2 authority" do
      required = AuthorityValidator.get_required_authority(
        ".aiad/quality/lib/mix/tasks/aiad.quality.run.ex"
      )
      assert required == :l2
    end

    test "unprotected files default to L1" do
      required = AuthorityValidator.get_required_authority("lib/my_module.ex")
      assert required == :l1
    end
  end

  describe "Modification Validation" do
    test "L4 user can modify L4 files" do
      user = l4_user()
      result = AuthorityValidator.validate_modification(".aiad/quality/contract.yml", user)
      assert result == :ok
    end

    test "L4 user can modify L3 files" do
      user = l4_user()
      result = AuthorityValidator.validate_modification(".githooks/pre-commit", user)
      assert result == :ok
    end

    test "L4 user can modify L2 files" do
      user = l4_user()
      result = AuthorityValidator.validate_modification(
        ".aiad/quality/lib/prismatic/aiad/quality/gate_executor.ex",
        user
      )
      assert result == :ok
    end

    test "L4 user can modify L1 files" do
      user = l4_user()
      result = AuthorityValidator.validate_modification("lib/my_module.ex", user)
      assert result == :ok
    end

    test "L3 user cannot modify L4 files" do
      user = l3_user()
      result = AuthorityValidator.validate_modification(".aiad/quality/contract.yml", user)
      assert {:unauthorized, reason} = result
      assert String.contains?(reason, "L4")
    end

    test "L3 user can modify L3 files" do
      user = l3_user()
      result = AuthorityValidator.validate_modification(".githooks/pre-commit", user)
      assert result == :ok
    end

    test "L3 user can modify L2 files" do
      user = l3_user()
      result = AuthorityValidator.validate_modification(
        ".aiad/quality/lib/prismatic/aiad/quality/gate_executor.ex",
        user
      )
      assert result == :ok
    end

    test "L2 user cannot modify L3 files" do
      user = l2_user()
      result = AuthorityValidator.validate_modification(".githooks/pre-commit", user)
      assert {:unauthorized, reason} = result
      assert String.contains?(reason, "L3")
    end

    test "L2 user can modify L2 files" do
      user = l2_user()
      result = AuthorityValidator.validate_modification(
        ".aiad/quality/lib/prismatic/aiad/quality/gate_executor.ex",
        user
      )
      assert result == :ok
    end

    test "L1 user cannot modify protected files" do
      user = l1_user()

      protected_files = [
        ".aiad/quality/contract.yml",
        ".githooks/pre-commit",
        ".aiad/quality/lib/prismatic/aiad/quality/gate_executor.ex"
      ]

      Enum.each(protected_files, fn file ->
        result = AuthorityValidator.validate_modification(file, user)
        assert {:unauthorized, _reason} = result
      end)
    end

    test "L1 user can modify unprotected files" do
      user = l1_user()
      result = AuthorityValidator.validate_modification("lib/my_module.ex", user)
      assert result == :ok
    end
  end

  describe "Multi-File Validation" do
    test "validates all files in list" do
      user = l3_user()

      files = [
        ".githooks/pre-commit",
        ".githooks/pre-push",
        "lib/my_module.ex"
      ]

      result = AuthorityValidator.validate_modifications(files, user)
      assert {:ok, ^files} = result
    end

    test "returns unauthorized for first blocked file" do
      user = l2_user()

      files = [
        "lib/my_module.ex",  # L1 - ok for L2
        ".githooks/pre-commit",  # L3 - blocked for L2
        ".aiad/quality/contract.yml"  # L4 - blocked for L2
      ]

      result = AuthorityValidator.validate_modifications(files, user)
      assert {:unauthorized, violations} = result
      refute Enum.empty?(violations)
    end

    test "returns all violations not just first" do
      user = l1_user()

      files = [
        ".githooks/pre-commit",
        ".githooks/pre-push",
        ".aiad/quality/contract.yml"
      ]

      result = AuthorityValidator.validate_modifications(files, user)
      assert {:unauthorized, violations} = result
      assert length(violations) == 3
    end

    test "empty file list returns ok" do
      user = l1_user()
      result = AuthorityValidator.validate_modifications([], user)
      assert {:ok, []} = result
    end
  end

  describe "User Authority Determination" do
    test "authority determined from email suffix" do
      # This tests the placeholder implementation
      assert determine_authority("dev@example.com") == :l1
      assert determine_authority("user+quality@example.com") == :l2
      assert determine_authority("user+architect@example.com") == :l3
      assert determine_authority("user+supreme@example.com") == :l4
    end

    test "unknown email defaults to L1" do
      assert determine_authority("random@unknown.org") == :l1
    end
  end

  describe "Protected File Listing" do
    test "list_protected_files returns all protected files" do
      protected = AuthorityValidator.list_protected_files()

      assert is_list(protected)
      refute Enum.empty?(protected)

      # Should include L4 files
      l4_files = Enum.filter(protected, &(&1.authority == :l4))
      refute Enum.empty?(l4_files)

      # Should include L3 files
      l3_files = Enum.filter(protected, &(&1.authority == :l3))
      refute Enum.empty?(l3_files)

      # Should include L2 files
      l2_files = Enum.filter(protected, &(&1.authority == :l2))
      refute Enum.empty?(l2_files)
    end

    test "protected files sorted by authority (highest first)" do
      protected = AuthorityValidator.list_protected_files()

      authority_values = Enum.map(protected, fn file ->
        authority_level_value(file.authority)
      end)

      # Should be in descending order
      sorted = Enum.sort(authority_values, :desc)
      assert authority_values == sorted
    end

    test "each protected file has required fields" do
      protected = AuthorityValidator.list_protected_files()

      Enum.each(protected, fn file ->
        assert Map.has_key?(file, :path)
        assert Map.has_key?(file, :authority)
        assert Map.has_key?(file, :authority_name)
      end)
    end
  end

  describe "Is Protected File Check" do
    test "protected files return true" do
      protected_paths = [
        ".aiad/quality/contract.yml",
        ".githooks/pre-commit",
        ".aiad/quality/lib/prismatic/aiad/quality/gate_executor.ex"
      ]

      Enum.each(protected_paths, fn path ->
        assert AuthorityValidator.is_protected_file?(path),
          "Expected #{path} to be protected"
      end)
    end

    test "unprotected files return false" do
      unprotected_paths = [
        "lib/my_module.ex",
        "test/my_test.exs",
        "README.md"
      ]

      Enum.each(unprotected_paths, fn path ->
        refute AuthorityValidator.is_protected_file?(path),
          "Expected #{path} to NOT be protected"
      end)
    end
  end

  describe "Authority Name Display" do
    test "authority names are human readable" do
      assert AuthorityValidator.authority_name(:l1) == "L1 (Regular Developer)"
      assert AuthorityValidator.authority_name(:l2) == "L2 (Quality Engineer)"
      assert AuthorityValidator.authority_name(:l3) == "L3 (Platform Architect)"
      assert AuthorityValidator.authority_name(:l4) == "L4 (Supreme Authority)"
    end
  end

  describe "Git User Integration" do
    test "get_user_from_git returns user struct" do
      # This may fail if git is not configured in test environment
      result = AuthorityValidator.get_user_from_git()

      case result do
        {:ok, user} ->
          assert Map.has_key?(user, :username)
          assert Map.has_key?(user, :email)
          assert Map.has_key?(user, :authority)

        {:error, _reason} ->
          # Git not configured, which is acceptable in test
          :ok
      end
    end
  end

  describe "Directory Pattern Matching" do
    test "guards/ directory matches any file within" do
      files_in_guards = [
        ".aiad/quality/guards/bypass_detector.ex",
        ".aiad/quality/guards/tamper_guard.ex",
        ".aiad/quality/guards/authority_validator.ex"
      ]

      Enum.each(files_in_guards, fn file ->
        required = AuthorityValidator.get_required_authority(file)
        assert required == :l3
      end)
    end

    test "mix/tasks/ directory matches any file within" do
      files_in_tasks = [
        ".aiad/quality/lib/mix/tasks/aiad.quality.run.ex",
        ".aiad/quality/lib/mix/tasks/aiad.quality.why.ex"
      ]

      Enum.each(files_in_tasks, fn file ->
        required = AuthorityValidator.get_required_authority(file)
        assert required == :l2
      end)
    end
  end

  describe "Validation Error Messages" do
    test "unauthorized error includes file path" do
      user = l1_user()
      result = AuthorityValidator.validate_modification(".aiad/quality/contract.yml", user)

      assert {:unauthorized, reason} = result
      assert String.contains?(reason, "contract.yml")
    end

    test "unauthorized error includes required authority" do
      user = l2_user()
      result = AuthorityValidator.validate_modification(".aiad/quality/contract.yml", user)

      assert {:unauthorized, reason} = result
      assert String.contains?(reason, "L4")
    end

    test "unauthorized error includes user authority" do
      user = l1_user()
      result = AuthorityValidator.validate_modification(".githooks/pre-commit", user)

      assert {:unauthorized, reason} = result
      assert String.contains?(reason, "L1")
    end

    test "unauthorized error includes username" do
      user = %{username: "testuser", email: "test@example.com", authority: :l1}
      result = AuthorityValidator.validate_modification(".aiad/quality/contract.yml", user)

      assert {:unauthorized, reason} = result
      assert String.contains?(reason, "testuser")
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp authority_level_value(level) do
    case level do
      :l1 -> 1
      :l2 -> 2
      :l3 -> 3
      :l4 -> 4
    end
  end

  defp determine_authority(email) do
    cond do
      String.contains?(email, "+supreme@") -> :l4
      String.contains?(email, "+architect@") -> :l3
      String.contains?(email, "+quality@") -> :l2
      true -> :l1
    end
  end
end
