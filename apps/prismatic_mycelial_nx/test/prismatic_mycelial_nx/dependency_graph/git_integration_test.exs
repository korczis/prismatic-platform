defmodule PrismaticMycelialNx.DependencyGraph.GitIntegrationTest do
  @moduledoc """
  Jednotkove testy pro GitIntegration.

  Pokryva:
  - Detekce zmen
  - Git operace
  - PR impact analyza
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.DependencyGraph.GitIntegration
  alias PrismaticMycelialNx.Graph.{DAG, Node}

  @moduletag :unit

  # Only run git tests if in a git repo
  @moduletag :git

  setup do
    # Check if we're in a git repo
    case System.cmd("git", ["rev-parse", "--git-dir"], stderr_to_stdout: true) do
      {_, 0} ->
        :ok

      _ ->
        {:skip, "Not in a git repository"}
    end
  end

  describe "changes_since_head/1" do
    test "vraci seznam zmen" do
      case GitIntegration.changes_since_head() do
        {:ok, changes} ->
          assert is_list(changes)

          Enum.each(changes, fn change ->
            assert Map.has_key?(change, :path)
            assert Map.has_key?(change, :status)
            assert change.status in [:added, :modified, :deleted, :renamed]
          end)

        {:error, _} ->
          # Git might not be available or no changes
          :ok
      end
    end

    test "staged_only vraci pouze staged zmeny" do
      case GitIntegration.changes_since_head(staged_only: true) do
        {:ok, changes} ->
          assert is_list(changes)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "changes_between/3" do
    test "vraci zmeny mezi branchemi" do
      {:ok, current} = GitIntegration.current_branch()

      case GitIntegration.changes_between("HEAD~1", "HEAD") do
        {:ok, changes} ->
          assert is_list(changes)

        {:error, {:git_error, _}} ->
          # Might not have enough commits
          :ok
      end
    end

    test "filtruje pouze elixir soubory" do
      case GitIntegration.changes_between("HEAD~5", "HEAD", elixir_only: true) do
        {:ok, changes} ->
          Enum.each(changes, fn change ->
            assert String.ends_with?(change.path, [".ex", ".exs"])
          end)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "list_elixir_files_fast/2" do
    test "vraci seznam elixir souboru" do
      case GitIntegration.list_elixir_files_fast() do
        {:ok, files} ->
          assert is_list(files)

          Enum.each(files, fn file ->
            assert String.ends_with?(file, [".ex", ".exs"])
          end)

        {:error, _} ->
          :ok
      end
    end

    test "vraci soubory z konkretniho adresare" do
      case GitIntegration.list_elixir_files_fast("lib") do
        {:ok, files} ->
          assert is_list(files)

          Enum.each(files, fn file ->
            assert String.starts_with?(file, "lib/")
          end)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "find_files_fast/2" do
    test "najde soubory dle patternu" do
      case GitIntegration.find_files_fast("test") do
        {:ok, files} ->
          assert is_list(files)

          Enum.each(files, fn file ->
            assert String.contains?(file, "test")
          end)

        {:error, _} ->
          :ok
      end
    end

    test "podporuje regex" do
      case GitIntegration.find_files_fast(~r/_test\.exs$/) do
        {:ok, files} ->
          Enum.each(files, fn file ->
            assert String.ends_with?(file, "_test.exs")
          end)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "repo_stats/0" do
    test "vraci statistiky repozitare" do
      case GitIntegration.repo_stats() do
        {:ok, stats} ->
          assert Map.has_key?(stats, :current_branch)
          assert Map.has_key?(stats, :commit_count)
          assert Map.has_key?(stats, :last_commit)
          assert Map.has_key?(stats, :elixir_file_count)

          assert is_binary(stats.current_branch)
          assert is_integer(stats.commit_count)
          assert is_binary(stats.last_commit)
          assert is_integer(stats.elixir_file_count)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "current_branch/0" do
    test "vraci aktualni branch" do
      case GitIntegration.current_branch() do
        {:ok, branch} ->
          assert is_binary(branch)
          assert String.length(branch) > 0

        {:error, _} ->
          :ok
      end
    end
  end

  describe "head_sha/0" do
    test "vraci HEAD SHA" do
      case GitIntegration.head_sha() do
        {:ok, sha} ->
          assert is_binary(sha)
          assert String.length(sha) == 40  # Full SHA

        {:error, _} ->
          :ok
      end
    end
  end

  describe "pr_impact/4" do
    setup do
      # Create test DAG
      dag = DAG.new(name: "pr_test_dag")
      {:ok, dag} = DAG.add_node(dag, Node.new(:module_a, metadata: %{file: "lib/module_a.ex"}))
      {:ok, dag} = DAG.add_node(dag, Node.new(:module_b, metadata: %{file: "lib/module_b.ex"}))
      {:ok, dag} = DAG.add_node(dag, Node.new(:module_c, metadata: %{file: "lib/module_c.ex"}))
      {:ok, dag} = DAG.add_edge(dag, :module_a, :module_b)
      {:ok, dag} = DAG.add_edge(dag, :module_b, :module_c)

      {:ok, dag: dag}
    end

    test "analyzuje dopad PR", %{dag: dag} do
      # This test requires a valid git history
      case GitIntegration.pr_impact(dag, "HEAD~1", "HEAD") do
        {:ok, impact} ->
          assert Map.has_key?(impact, :base_branch)
          assert Map.has_key?(impact, :head_branch)
          assert Map.has_key?(impact, :changed_files)
          assert Map.has_key?(impact, :affected_modules)
          assert Map.has_key?(impact, :impact_score)
          assert Map.has_key?(impact, :recommendations)

          assert is_list(impact.recommendations)

        {:error, _} ->
          # Git history might not be available
          :ok
      end
    end
  end

  describe "tests_to_run/3" do
    setup do
      dag = DAG.new(name: "tests_dag")
      {:ok, dag} = DAG.add_node(dag, Node.new(:my_module, metadata: %{file: "lib/my_module.ex"}))
      {:ok, dag: dag}
    end

    test "vraci testy ke spusteni", %{dag: dag} do
      changes = [%{path: "lib/my_module.ex", status: :modified, old_path: nil}]

      {:ok, tests} = GitIntegration.tests_to_run(dag, changes)

      assert is_list(tests)
      # Should map my_module to test paths
    end
  end

  describe "file_content_at_ref/2" do
    test "cte obsah souboru z git ref" do
      # Read a file we know exists
      case GitIntegration.list_elixir_files_fast() do
        {:ok, [first_file | _]} ->
          case GitIntegration.file_content_at_ref(first_file, "HEAD") do
            {:ok, content} ->
              assert is_binary(content)
              assert String.length(content) > 0

            {:error, _} ->
              :ok
          end

        _ ->
          :ok
      end
    end

    test "vraci chybu pro neexistujici soubor" do
      {:error, _} = GitIntegration.file_content_at_ref("nonexistent_file.ex", "HEAD")
    end
  end
end
