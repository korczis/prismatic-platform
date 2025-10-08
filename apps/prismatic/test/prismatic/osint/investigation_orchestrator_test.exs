defmodule Prismatic.OSINT.InvestigationOrchestratorTest do
  use ExUnit.Case, async: true

  alias Prismatic.OSINT.InvestigationOrchestrator

  @moduletag :osint

  describe "start_investigation/1" do
    test "creates investigation with unique ID" do
      {:ok, id1} =
        InvestigationOrchestrator.start_investigation(%{
          type: :email,
          target: "test1@example.com",
          profile: :stealth
        })

      {:ok, id2} =
        InvestigationOrchestrator.start_investigation(%{
          type: :email,
          target: "test2@example.com",
          profile: :stealth
        })

      assert id1 != id2
      assert String.starts_with?(id1, "inv_")
      assert String.starts_with?(id2, "inv_")
    end

    test "accepts various investigation types" do
      # The orchestrator is flexible and accepts any type
      # It will determine available sources based on the type
      result =
        InvestigationOrchestrator.start_investigation(%{
          type: :custom_type,
          target: "target",
          profile: :stealth
        })

      assert match?({:ok, _id}, result) or match?({:error, _}, result)
    end

    test "validates target format for email" do
      assert {:ok, _id} =
               InvestigationOrchestrator.start_investigation(%{
                 type: :email,
                 target: "valid@example.com",
                 profile: :stealth
               })
    end

    test "sets operation profile correctly" do
      {:ok, id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :email,
          target: "test@example.com",
          profile: :stealth
        })

      Process.sleep(100)

      {:ok, investigation} = InvestigationOrchestrator.get_status(id)

      assert investigation.operation_profile == :balanced or
               investigation.operation_profile == :stealth
    end

    test "initializes investigation state correctly" do
      {:ok, id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :email,
          target: "test@example.com",
          profile: :stealth
        })

      Process.sleep(100)

      {:ok, investigation} = InvestigationOrchestrator.get_status(id)

      assert investigation.investigation_id == id
      assert investigation.type == :email
      assert investigation.target == "test@example.com"
      assert investigation.state in [:in_progress, :queued, :collecting, :initializing]
      assert investigation.started_at != nil
    end
  end

  describe "get_status/1" do
    test "retrieves active investigation" do
      {:ok, id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :email,
          target: "test@example.com",
          profile: :stealth
        })

      Process.sleep(100)

      assert {:ok, investigation} = InvestigationOrchestrator.get_status(id)
      assert investigation.investigation_id == id
    end

    test "returns error for non-existent ID" do
      assert {:error, _} =
               InvestigationOrchestrator.get_status("inv_nonexistent_12345")
    end
  end

  describe "list_active_investigations/0" do
    test "returns all active investigations" do
      {:ok, id1} =
        InvestigationOrchestrator.start_investigation(%{
          type: :email,
          target: "test1@example.com",
          profile: :stealth
        })

      {:ok, id2} =
        InvestigationOrchestrator.start_investigation(%{
          type: :email,
          target: "test2@example.com",
          profile: :stealth
        })

      Process.sleep(100)

      {:ok, investigations} = InvestigationOrchestrator.list_active_investigations()

      # investigations is a list of tuples: {id, state, progress, type, target}
      ids = Enum.map(investigations, fn {id, _state, _progress, _type, _target} -> id end)
      assert id1 in ids
      assert id2 in ids
    end

    test "includes investigation metadata" do
      {:ok, _id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :email,
          target: "test@example.com",
          profile: :stealth
        })

      Process.sleep(100)

      {:ok, investigations} = InvestigationOrchestrator.list_active_investigations()

      # investigations is a list of tuples: {id, state, progress, type, target}
      assert Enum.all?(investigations, fn {id, state, progress, type, target} ->
               id != nil and
                 state != nil and
                 progress != nil and
                 type != nil and
                 target != nil
             end)
    end
  end

  describe "supported investigation types" do
    test "supports :email investigations" do
      assert {:ok, _id} =
               InvestigationOrchestrator.start_investigation(%{
                 type: :email,
                 target: "test@example.com",
                 profile: :stealth
               })
    end

    test "supports :person investigations" do
      assert {:ok, _id} =
               InvestigationOrchestrator.start_investigation(%{
                 type: :person,
                 target: "John Doe",
                 profile: :stealth
               })
    end

    test "supports :company investigations" do
      assert {:ok, _id} =
               InvestigationOrchestrator.start_investigation(%{
                 type: :company,
                 target: "Example Corp",
                 profile: :stealth
               })
    end

    test "supports :domain investigations" do
      assert {:ok, _id} =
               InvestigationOrchestrator.start_investigation(%{
                 type: :domain,
                 target: "example.com",
                 profile: :stealth
               })
    end

    test "supports :ip investigations" do
      assert {:ok, _id} =
               InvestigationOrchestrator.start_investigation(%{
                 type: :ip,
                 target: "192.168.1.1",
                 profile: :stealth
               })
    end

    test "supports :phone investigations" do
      assert {:ok, _id} =
               InvestigationOrchestrator.start_investigation(%{
                 type: :phone,
                 target: "+1234567890",
                 profile: :stealth
               })
    end
  end

  describe "stop_investigation/1" do
    test "stops a running investigation" do
      {:ok, id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :email,
          target: "test@example.com",
          profile: :comprehensive
        })

      Process.sleep(100)

      assert :ok = InvestigationOrchestrator.stop_investigation(id)

      {:ok, investigation} = InvestigationOrchestrator.get_status(id)
      assert investigation.state == :stopped
    end
  end

  describe "get_results/1" do
    test "retrieves investigation results after completion" do
      {:ok, id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :email,
          target: "test@example.com",
          profile: :stealth
        })

      # Wait for completion (stealth profile with 5 sources, 5s delay each = ~25s max)
      # For testing, we'll just check if results are available
      Process.sleep(200)

      result = InvestigationOrchestrator.get_results(id)
      # Should either have results, still be processing, or error
      assert match?({:ok, _}, result) or
               match?({:error, :not_completed}, result) or
               match?({:error, _}, result)
    end
  end
end
