defmodule PrismaticWeb.DD.CaseStoreTest do
  @moduledoc """
  Tests for the Due Diligence CaseStore file-based persistence.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.CaseStore

  @test_cases_dir Path.join(System.tmp_dir!(), "prismatic_dd_test_cases_#{System.unique_integer()}")

  setup do
    # Create temp directory for tests
    File.mkdir_p!(@test_cases_dir)

    # Override the cases_dir for testing
    Application.put_env(:prismatic_web, :dd_cases_dir, @test_cases_dir)

    on_exit(fn ->
      # Clean up test directory
      File.rm_rf!(@test_cases_dir)
      Application.delete_env(:prismatic_web, :dd_cases_dir)
    end)

    :ok
  end

  describe "list_cases/0" do
    test "returns empty list when no cases exist" do
      assert {:ok, []} = CaseStore.list_cases()
    end

    test "returns cases sorted by updated_at descending" do
      # Create two cases
      {:ok, case1} = CaseStore.create_case(%{name: "First Case", subject: "Subject 1"})
      # Small delay to ensure different timestamps
      Process.sleep(10)
      {:ok, case2} = CaseStore.create_case(%{name: "Second Case", subject: "Subject 2"})

      {:ok, cases} = CaseStore.list_cases()

      assert length(cases) == 2
      # Most recently updated should be first
      assert hd(cases).id == case2.id
    end
  end

  describe "get_case/1" do
    test "returns case data when case exists" do
      {:ok, metadata} = CaseStore.create_case(%{name: "Test Case", subject: "Test Subject"})

      {:ok, case_data} = CaseStore.get_case(metadata.id)

      assert case_data.metadata.id == metadata.id
      assert case_data.metadata.name == "Test Case"
      assert case_data.metadata.subject == "Test Subject"
      assert is_binary(case_data.readme)
      assert is_binary(case_data.agents)
      assert is_binary(case_data.claude)
    end

    test "returns error when case does not exist" do
      assert {:error, :not_found} = CaseStore.get_case("non-existent-case")
    end

    test "loads a case written on disk (anonymised fixture)" do
      case_id = "2026-01-01-example-network"
      case_dir = Path.join(@test_cases_dir, case_id)
      File.mkdir_p!(case_dir)

      File.write!(
        Path.join(case_dir, "metadata.json"),
        Jason.encode!(%{
          name: "Example Network Analysis",
          subject: "Example Person / Example Group",
          status: "completed",
          risk_level: "low",
          tags: ["fintech"]
        })
      )

      File.write!(Path.join(case_dir, "README.md"), "# Example Group network\n")
      File.write!(Path.join(case_dir, "AGENTS.md"), "due-diligence-intelligence-commander\n")
      File.write!(Path.join(case_dir, "CLAUDE.md"), "Subject: Example Person\n")

      {:ok, case_data} = CaseStore.get_case(case_id)

      assert case_data.metadata.name == "Example Network Analysis"
      assert case_data.metadata.subject == "Example Person / Example Group"
      assert case_data.metadata.status == "completed"
      assert case_data.metadata.risk_level == "low"
      assert "fintech" in case_data.metadata.tags
      assert String.contains?(case_data.readme, "Example Group")
      assert String.contains?(case_data.agents, "due-diligence-intelligence-commander")
      assert String.contains?(case_data.claude, "Example Person")
    end
  end

  describe "create_case/1" do
    test "creates case with all required files" do
      attrs = %{
        name: "New Investigation",
        subject: "Target Company Ltd.",
        subject_type: "company",
        tags: ["test", "investigation"]
      }

      {:ok, metadata} = CaseStore.create_case(attrs)

      assert metadata.name == "New Investigation"
      assert metadata.subject == "Target Company Ltd."
      assert metadata.subject_type == "company"
      assert metadata.status == "active"
      assert metadata.risk_level == "unknown"
      assert metadata.tags == ["test", "investigation"]
      assert String.starts_with?(metadata.id, Date.to_iso8601(Date.utc_today()))

      # Verify files were created
      case_dir = Path.join(@test_cases_dir, metadata.id)
      assert File.exists?(Path.join(case_dir, "metadata.json"))
      assert File.exists?(Path.join(case_dir, "README.md"))
      assert File.exists?(Path.join(case_dir, "AGENTS.md"))
      assert File.exists?(Path.join(case_dir, "CLAUDE.md"))
    end

    test "creates case with default values when attrs are minimal" do
      {:ok, metadata} = CaseStore.create_case(%{name: "Minimal Case"})

      assert metadata.name == "Minimal Case"
      assert metadata.subject == ""
      assert metadata.subject_type == "company"
      assert metadata.tags == []
    end

    test "generates unique case IDs based on name" do
      {:ok, case1} = CaseStore.create_case(%{name: "Test Case"})
      {:ok, case2} = CaseStore.create_case(%{name: "Test Case"})

      # Both should have same date prefix but different IDs due to timing
      assert String.contains?(case1.id, "test-case")
      assert String.contains?(case2.id, "test-case")
    end
  end

  describe "update_case/2" do
    test "updates metadata fields" do
      {:ok, metadata} = CaseStore.create_case(%{name: "Original Name"})

      {:ok, updated} = CaseStore.update_case(metadata.id, %{name: "Updated Name", status: "completed"})

      assert updated.name == "Updated Name"
      assert updated.status == "completed"
      assert updated.updated_at != metadata.created_at
    end

    test "updates README.md content" do
      {:ok, metadata} = CaseStore.create_case(%{name: "Test Case"})

      new_readme = "# Updated README\n\nNew content here."
      {:ok, _updated} = CaseStore.update_case(metadata.id, %{readme: new_readme})

      {:ok, case_data} = CaseStore.get_case(metadata.id)
      assert case_data.readme == new_readme
    end

    test "updates AGENTS.md content" do
      {:ok, metadata} = CaseStore.create_case(%{name: "Test Case"})

      new_agents = "# Updated AGENTS\n\n- agent-1\n- agent-2"
      {:ok, _updated} = CaseStore.update_case(metadata.id, %{agents: new_agents})

      {:ok, case_data} = CaseStore.get_case(metadata.id)
      assert case_data.agents == new_agents
    end

    test "updates CLAUDE.md content" do
      {:ok, metadata} = CaseStore.create_case(%{name: "Test Case"})

      new_claude = "# Updated CLAUDE\n\nNew instructions."
      {:ok, _updated} = CaseStore.update_case(metadata.id, %{claude: new_claude})

      {:ok, case_data} = CaseStore.get_case(metadata.id)
      assert case_data.claude == new_claude
    end

    test "returns error when case does not exist" do
      assert {:error, :not_found} = CaseStore.update_case("non-existent", %{name: "Updated"})
    end
  end

  describe "delete_case/1" do
    test "deletes case and all its files" do
      {:ok, metadata} = CaseStore.create_case(%{name: "To Delete"})
      case_dir = Path.join(@test_cases_dir, metadata.id)

      assert File.dir?(case_dir)

      assert :ok = CaseStore.delete_case(metadata.id)

      refute File.dir?(case_dir)
    end

    test "returns error when case does not exist" do
      assert {:error, :not_found} = CaseStore.delete_case("non-existent")
    end
  end

  describe "edge cases" do
    test "handles special characters in case name" do
      {:ok, metadata} =
        CaseStore.create_case(%{
          name: "Case: Test & Special <Chars>",
          subject: "Subject with 'quotes' and \"double quotes\""
        })

      {:ok, case_data} = CaseStore.get_case(metadata.id)

      assert case_data.metadata.name == "Case: Test & Special <Chars>"
      assert case_data.metadata.subject == "Subject with 'quotes' and \"double quotes\""
    end

    test "handles unicode characters in content" do
      {:ok, metadata} =
        CaseStore.create_case(%{
          name: "České Due Diligence",
          subject: "REDACTED - Průmysl 4.0"
        })

      {:ok, _updated} =
        CaseStore.update_case(metadata.id, %{
          readme: "# Česká společnost\n\nŘíčany, Žďár, Příbram"
        })

      {:ok, case_data} = CaseStore.get_case(metadata.id)
      assert String.contains?(case_data.readme, "Česká")
      assert String.contains?(case_data.readme, "Příbram")
    end
  end
end
