defmodule PrismaticTrinityNexus.InvestigationTest do
  use ExUnit.Case, async: false

  alias PrismaticTrinityNexus.Investigation

  describe "create/2" do
    test "creates investigation with default options" do
      {:ok, investigation} = Investigation.create("example.com")

      assert investigation.target == "example.com"
      assert investigation.type == :domain
      assert investigation.priority == :normal
      assert investigation.status == :initializing
      assert is_binary(investigation.id)
      assert %DateTime{} = investigation.created_at
      assert investigation.started_at == nil
      assert investigation.completed_at == nil
      assert is_map(investigation.config)
      assert is_list(investigation.config.sources)
      assert is_list(investigation.config.ai_models)
      assert is_list(investigation.config.agents)
    end

    test "detects email investigation type" do
      {:ok, investigation} = Investigation.create("user@example.com")

      assert investigation.type == :email
      assert "haveibeenpwned" in investigation.config.sources
    end

    test "detects domain investigation type" do
      {:ok, investigation} = Investigation.create("suspicious-domain.com")

      assert investigation.type == :domain
      assert "whois" in investigation.config.sources
    end

    test "detects business investigation type (Czech ICO)" do
      {:ok, investigation} = Investigation.create("12345678")

      assert investigation.type == :business
      assert "ares_cz" in investigation.config.sources
    end

    test "detects person investigation type" do
      {:ok, investigation} = Investigation.create("John Doe")

      assert investigation.type == :person
      assert "pipl" in investigation.config.sources
    end

    test "accepts custom options" do
      {:ok, investigation} =
        Investigation.create("target.com",
          type: :comprehensive,
          priority: :high,
          metadata: %{case_id: "CASE-001"}
        )

      assert investigation.type == :comprehensive
      assert investigation.priority == :high
      assert investigation.metadata == %{case_id: "CASE-001"}
    end

    test "generates unique IDs" do
      {:ok, inv1} = Investigation.create("target1.com")
      {:ok, inv2} = Investigation.create("target2.com")

      assert inv1.id != inv2.id
    end

    test "sets config sources based on email type" do
      {:ok, investigation} = Investigation.create("test@domain.org")

      expected_sources = [
        "haveibeenpwned",
        "dehashed",
        "hunter_io",
        "clearbit",
        "fullcontact",
        "pipl",
        "social_searcher",
        "google_dorking"
      ]

      assert investigation.config.sources == expected_sources
    end

    test "sets config sources based on domain type" do
      {:ok, investigation} = Investigation.create("test-domain.org")

      assert "whois" in investigation.config.sources
      assert "dns_records" in investigation.config.sources
      assert "certificate_transparency" in investigation.config.sources
      assert "shodan" in investigation.config.sources
    end

    test "sets config sources based on business type" do
      {:ok, investigation} = Investigation.create("87654321")

      assert "ares_cz" in investigation.config.sources
      assert "justice_cz" in investigation.config.sources
    end

    test "sets config agents based on investigation type" do
      {:ok, email_inv} = Investigation.create("user@test.com")
      assert "email-intelligence-specialist" in email_inv.config.agents

      {:ok, domain_inv} = Investigation.create("test-site.net")
      assert "network-intelligence-commander" in domain_inv.config.agents
    end

    test "sets default ai_models" do
      {:ok, investigation} = Investigation.create("target.com")

      assert :claude_sonnet in investigation.config.ai_models
      assert :gpt4 in investigation.config.ai_models
    end

    test "accepts custom ai_models" do
      {:ok, investigation} =
        Investigation.create("target.com", ai_models: [:claude_opus])

      assert investigation.config.ai_models == [:claude_opus]
    end

    test "truncates created_at to second precision" do
      {:ok, investigation} = Investigation.create("target.com")

      assert investigation.created_at.microsecond == {0, 0}
    end

    test "passes extra options through to config.options" do
      {:ok, investigation} =
        Investigation.create("target.com", depth: 3, timeout: 5000)

      assert {:depth, 3} in investigation.config.options
      assert {:timeout, 5000} in investigation.config.options
    end
  end

  describe "get!/1" do
    test "retrieves existing investigation" do
      {:ok, investigation} = Investigation.create("findme.com")

      found = Investigation.get!(investigation.id)
      assert found.id == investigation.id
      assert found.target == "findme.com"
    end

    test "raises for non-existent investigation" do
      assert_raise RuntimeError, ~r/Investigation not found/, fn ->
        Investigation.get!("nonexistent-id")
      end
    end

    test "returns the full investigation struct" do
      {:ok, investigation} =
        Investigation.create("full-check.com",
          priority: :urgent,
          metadata: %{ref: "abc"}
        )

      found = Investigation.get!(investigation.id)
      assert found.priority == :urgent
      assert found.metadata == %{ref: "abc"}
      assert found.status == :initializing
      assert found.config.sources == investigation.config.sources
    end
  end

  describe "list_active/0" do
    test "returns a list" do
      {:ok, _investigation} = Investigation.create("listed.com")

      active = Investigation.list_active()
      assert is_list(active)
      assert length(active) >= 1
    end

    test "returns PIDs due to match spec selecting $2 (pid) instead of $3 (value)" do
      # NOTE: The current implementation's Registry.select match spec
      # {{:"$1", :"$2", :"$3"}, [], [:"$2"]} returns $2 which is the PID,
      # not the investigation struct ($3). This documents the actual behavior.
      {:ok, _investigation} = Investigation.create("pid-test.com")

      active = Investigation.list_active()
      assert Enum.all?(active, &is_pid/1)
    end

    test "includes entries from the calling process" do
      {:ok, _inv1} = Investigation.create("active1.com")
      {:ok, _inv2} = Investigation.create("active2.com")

      active = Investigation.list_active()
      # Should have at least the two we just created
      assert length(active) >= 2
    end

    test "does not include entries from dead processes" do
      # Track how many entries exist before spawning
      before = Investigation.list_active()
      before_count = length(before)

      # Spawn a short-lived process that registers and then dies,
      # cleaning up its Registry entries
      task =
        Task.async(fn ->
          Investigation.create("ephemeral.com")
        end)

      Task.await(task)

      # After the spawned process dies, its Registry entries are cleaned up.
      # Give the Registry time to process the DOWN message.
      # Poll up to 500ms for the entry to be removed.
      result =
        Enum.reduce_while(1..10, :not_cleaned, fn _, _acc ->
          Process.sleep(50)
          after_list = Investigation.list_active()

          if length(after_list) == before_count do
            {:halt, :cleaned}
          else
            {:cont, :not_cleaned}
          end
        end)

      assert result == :cleaned
    end
  end

  describe "update_status/2" do
    test "returns ok tuple with updated status" do
      {:ok, investigation} = Investigation.create("status-test.com")

      {:ok, updated} = Investigation.update_status(investigation, :active)
      assert updated.status == :active
    end

    test "sets started_at when transitioning to :active" do
      {:ok, investigation} = Investigation.create("start-test.com")

      {:ok, updated} = Investigation.update_status(investigation, :active)
      assert %DateTime{} = updated.started_at
      assert updated.started_at.microsecond == {0, 0}
    end

    test "does not set started_at for non-active status" do
      {:ok, investigation} = Investigation.create("no-start.com")

      {:ok, updated} = Investigation.update_status(investigation, :analyzing)
      assert updated.started_at == nil
    end

    test "sets completed_at when transitioning to :completed" do
      {:ok, investigation} = Investigation.create("complete-test.com")

      {:ok, updated} = Investigation.update_status(investigation, :completed)
      assert %DateTime{} = updated.completed_at
      assert updated.completed_at.microsecond == {0, 0}
    end

    test "sets completed_at when transitioning to :stopped" do
      {:ok, investigation} = Investigation.create("stop-test.com")

      {:ok, updated} = Investigation.update_status(investigation, :stopped)
      assert %DateTime{} = updated.completed_at
    end

    test "sets completed_at when transitioning to :failed" do
      {:ok, investigation} = Investigation.create("fail-test.com")

      {:ok, updated} = Investigation.update_status(investigation, :failed)
      assert %DateTime{} = updated.completed_at
    end

    test "preserves other investigation fields" do
      {:ok, investigation} =
        Investigation.create("preserve-test.com",
          priority: :high,
          metadata: %{ref: "X"}
        )

      {:ok, updated} = Investigation.update_status(investigation, :analyzing)
      assert updated.target == "preserve-test.com"
      assert updated.priority == :high
      assert updated.metadata == %{ref: "X"}
      assert updated.id == investigation.id
      assert updated.type == investigation.type
    end

    test "updated investigation is NOT retrievable via get! due to Registry re-registration" do
      # Registry.register/3 fails silently when the same process re-registers
      # the same key, so the Registry retains the ORIGINAL value. The return
      # value of persist_investigation is ignored, so update_status still
      # returns {:ok, updated}, but get! returns the original.
      {:ok, investigation} = Investigation.create("reregister-test.com")

      {:ok, updated} = Investigation.update_status(investigation, :active)
      assert updated.status == :active

      found = Investigation.get!(investigation.id)
      assert found.status == :initializing
    end
  end

  describe "struct" do
    test "Investigation struct has expected fields" do
      inv = %Investigation{}

      assert Map.has_key?(inv, :id)
      assert Map.has_key?(inv, :target)
      assert Map.has_key?(inv, :type)
      assert Map.has_key?(inv, :priority)
      assert Map.has_key?(inv, :status)
      assert Map.has_key?(inv, :created_at)
      assert Map.has_key?(inv, :started_at)
      assert Map.has_key?(inv, :completed_at)
      assert Map.has_key?(inv, :metadata)
      assert Map.has_key?(inv, :config)
    end
  end
end
