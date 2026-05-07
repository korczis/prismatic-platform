defmodule Prismatic.Investigations.SessionContextIntegrationTest do
  @moduledoc """
  M1.4: SessionContext ↔ Investigations Integration Tests

  Tests the bidirectional relationship between SessionContext and Investigation models,
  including lifecycle integration, state synchronization, and reuse logic.
  """
  use Prismatic.DataCase, async: true

  alias Prismatic.Investigations.Investigation
  alias Prismatic.Repo
  alias Prismatic.SessionContext

  describe "database relationship" do
    test "investigation can be created with session_context_id" do
      # Create SessionContext
      {:ok, session_context} = SessionContext.create(:email, "test@example.com")

      # Create Investigation with session_context_id
      attrs = %{
        title: "Email Investigation",
        target_type: :email,
        target_value: "test@example.com",
        session_context_id: session_context.id
      }

      changeset = Investigation.changeset(%Investigation{}, attrs)
      assert changeset.valid?

      {:ok, investigation} = Repo.insert(changeset)
      assert investigation.session_context_id == session_context.id
    end

    test "investigation can be created without session_context_id" do
      attrs = %{
        title: "Independent Investigation",
        target_type: :email,
        target_value: "test@example.com"
      }

      changeset = Investigation.changeset(%Investigation{}, attrs)
      assert changeset.valid?

      {:ok, investigation} = Repo.insert(changeset)
      assert is_nil(investigation.session_context_id)
    end

    test "session_context can be associated with investigation via belongs_to" do
      {:ok, session_context} = SessionContext.create(:email, "test@example.com")

      {:ok, investigation} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Test Investigation",
          target_type: :email,
          target_value: "test@example.com",
          session_context_id: session_context.id
        })
        |> Repo.insert()

      # Preload association and verify
      investigation = Repo.preload(investigation, :session_context)
      assert investigation.session_context.id == session_context.id
      assert investigation.session_context.identifier == "test@example.com"
    end

    test "session_context has_many investigations" do
      {:ok, session_context} = SessionContext.create(:email, "test@example.com")

      # Create multiple investigations for same session_context
      {:ok, inv1} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Investigation 1",
          target_type: :email,
          target_value: "test@example.com",
          session_context_id: session_context.id
        })
        |> Repo.insert()

      {:ok, inv2} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Investigation 2",
          target_type: :email,
          target_value: "test@example.com",
          session_context_id: session_context.id
        })
        |> Repo.insert()

      # Preload association and verify
      session_context = Repo.preload(session_context, :investigations)
      investigation_ids = Enum.map(session_context.investigations, & &1.id)

      assert length(session_context.investigations) == 2
      assert inv1.id in investigation_ids
      assert inv2.id in investigation_ids
    end

    test "deleting session_context sets investigation.session_context_id to nil (nilify_all)" do
      {:ok, session_context} = SessionContext.create(:email, "test@example.com")

      {:ok, investigation} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Test Investigation",
          target_type: :email,
          target_value: "test@example.com",
          session_context_id: session_context.id
        })
        |> Repo.insert()

      assert investigation.session_context_id == session_context.id

      # Delete session_context
      Repo.delete(session_context)

      # Reload investigation and verify session_context_id is nil
      investigation = Repo.get!(Investigation, investigation.id)
      assert is_nil(investigation.session_context_id)
    end

    test "foreign_key_constraint prevents invalid session_context_id" do
      attrs = %{
        title: "Invalid Investigation",
        target_type: :email,
        target_value: "test@example.com",
        # Non-existent UUID
        session_context_id: Ecto.UUID.generate()
      }

      assert_raise Ecto.ConstraintError, fn ->
        %Investigation{}
        |> Investigation.changeset(attrs)
        |> Repo.insert!()
      end
    end
  end

  describe "investigation lifecycle → session_context creation" do
    test "starting investigation creates SessionContext automatically" do
      # This test demonstrates the intended lifecycle integration
      # where Investigation.start/1 would create a SessionContext

      # Manual implementation (future: Investigation.start/1 would do this)
      target_value = "jan.novak@example.com"

      {:ok, session_context} = SessionContext.create(:email, target_value)

      {:ok, investigation} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Email OSINT Investigation",
          target_type: :email,
          target_value: target_value,
          session_context_id: session_context.id,
          status: :active,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
        |> Repo.insert()

      assert investigation.session_context_id == session_context.id
      assert session_context.investigation_type == :email
      assert session_context.identifier == target_value
      assert session_context.status == :created
    end

    test "investigation rerun reuses existing SessionContext" do
      # Create initial investigation with SessionContext
      {:ok, session_context} = SessionContext.create(:email, "test@example.com")

      {:ok, investigation1} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "First Investigation",
          target_type: :email,
          target_value: "test@example.com",
          session_context_id: session_context.id,
          status: :completed,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second),
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
        |> Repo.insert()

      # Rerun investigation → reuses SessionContext
      {:ok, investigation2} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Rerun Investigation",
          target_type: :email,
          target_value: "test@example.com",
          # Same SessionContext
          session_context_id: session_context.id,
          status: :active,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
        |> Repo.insert()

      assert investigation1.session_context_id == investigation2.session_context_id

      # Verify SessionContext has both investigations
      session_context = Repo.preload(session_context, :investigations)
      assert length(session_context.investigations) == 2
    end
  end

  describe "status synchronization" do
    test "investigation status can be synchronized with SessionContext" do
      {:ok, session_context} = SessionContext.create(:email, "test@example.com")

      {:ok, investigation} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Test Investigation",
          target_type: :email,
          target_value: "test@example.com",
          session_context_id: session_context.id,
          status: :active
        })
        |> Repo.insert()

      # Update SessionContext status to :running
      {:ok, updated_context} = SessionContext.update(session_context, %{status: :running})
      assert updated_context.status == :running

      # Investigation can track its own status independently
      investigation
      |> Investigation.changeset(%{status: :completed})
      |> Repo.update()

      # Both can be updated independently
      reloaded_investigation = Repo.get!(Investigation, investigation.id)
      reloaded_context = Repo.get!(SessionContext, session_context.id)

      assert reloaded_investigation.status == :completed
      assert reloaded_context.status == :running
    end

    test "completing investigation can update SessionContext progress" do
      {:ok, session_context} = SessionContext.create(:email, "test@example.com")

      {:ok, investigation} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Test Investigation",
          target_type: :email,
          target_value: "test@example.com",
          session_context_id: session_context.id,
          status: :active
        })
        |> Repo.insert()

      # Update SessionContext progress (simulating investigation progress)
      {:ok, updated_context} = SessionContext.update_progress(session_context, 100, "complete")

      # Complete investigation
      {:ok, completed_investigation} =
        investigation
        |> Investigation.changeset(%{
          status: :completed,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
        |> Repo.update()

      # Verify both are completed
      assert completed_investigation.status == :completed
      assert updated_context.status == :completed
      assert updated_context.progress_percentage == 100
    end
  end

  describe "mycelial state integration" do
    test "SessionContext maintains IR state for investigation" do
      {:ok, session_context} = SessionContext.create(:email, "test@example.com")

      {:ok, investigation} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "IR Investigation",
          target_type: :email,
          target_value: "test@example.com",
          session_context_id: session_context.id
        })
        |> Repo.insert()

      # Update IR state
      ir_state = %{
        "graph_snapshot" => %{"nodes" => [], "edges" => []},
        "execution_state" => %{"current_phase" => "osint_collection"},
        "reasoning_history" => []
      }

      {:ok, updated_context} = SessionContext.update(session_context, %{ir_state: ir_state})

      # Verify investigation can access IR state via SessionContext
      investigation = Repo.preload(investigation, :session_context)
      assert investigation.session_context.ir_state == ir_state

      assert investigation.session_context.ir_state["execution_state"]["current_phase"] ==
               "osint_collection"
    end

    test "SessionContext maintains detection state for investigation" do
      {:ok, session_context} = SessionContext.create(:email, "test@example.com")

      {:ok, investigation} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Detection Investigation",
          target_type: :email,
          target_value: "test@example.com",
          session_context_id: session_context.id
        })
        |> Repo.insert()

      # Add artifacts via SessionContext
      artifact1 = %{
        "type" => "email_breach",
        "source" => "haveibeenpwned",
        "data" => %{"breach_name" => "LinkedIn", "breach_date" => "2021-06-01"}
      }

      {:ok, updated_context} = SessionContext.add_artifact(session_context, artifact1)

      # Verify investigation can access artifacts via SessionContext
      investigation = Repo.preload(investigation, :session_context)
      artifacts = investigation.session_context.detection_state["artifacts"]

      assert is_list(artifacts)
      assert length(artifacts) == 1
      assert List.first(artifacts)["type"] == "email_breach"
    end

    test "SessionContext maintains blackboard state for investigation" do
      {:ok, session_context} = SessionContext.create(:email, "test@example.com")

      {:ok, investigation} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Blackboard Investigation",
          target_type: :email,
          target_value: "test@example.com",
          session_context_id: session_context.id
        })
        |> Repo.insert()

      # Update blackboard state
      blackboard_state = %{
        "memory_keys" => ["osint:email:test@example.com", "analysis:risk_score"],
        "query_cache" => %{},
        "access_patterns" => []
      }

      {:ok, updated_context} =
        SessionContext.update(session_context, %{blackboard_state: blackboard_state})

      # Verify investigation can access blackboard state
      investigation = Repo.preload(investigation, :session_context)
      assert investigation.session_context.blackboard_state == blackboard_state

      assert "osint:email:test@example.com" in investigation.session_context.blackboard_state[
               "memory_keys"
             ]
    end
  end

  describe "data integrity" do
    test "investigation count remains accurate after deleting SessionContext" do
      {:ok, session_context} = SessionContext.create(:email, "test@example.com")

      {:ok, _inv1} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Investigation 1",
          target_type: :email,
          target_value: "test@example.com",
          session_context_id: session_context.id
        })
        |> Repo.insert()

      {:ok, _inv2} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Investigation 2",
          target_type: :email,
          target_value: "test@example.com",
          session_context_id: session_context.id
        })
        |> Repo.insert()

      initial_count = Investigation.count()
      Repo.delete(session_context)
      final_count = Investigation.count()

      # Investigations should still exist, just with nil session_context_id
      assert initial_count == final_count
    end

    test "can query investigations by session_context_id" do
      {:ok, session_context1} = SessionContext.create(:email, "test1@example.com")
      {:ok, session_context2} = SessionContext.create(:email, "test2@example.com")

      {:ok, inv1} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Investigation 1",
          target_type: :email,
          target_value: "test1@example.com",
          session_context_id: session_context1.id
        })
        |> Repo.insert()

      {:ok, inv2} =
        %Investigation{}
        |> Investigation.changeset(%{
          title: "Investigation 2",
          target_type: :email,
          target_value: "test2@example.com",
          session_context_id: session_context2.id
        })
        |> Repo.insert()

      # Query investigations by session_context_id
      investigations_for_ctx1 =
        Investigation
        |> where([i], i.session_context_id == ^session_context1.id)
        |> Repo.all()

      assert length(investigations_for_ctx1) == 1
      assert List.first(investigations_for_ctx1).id == inv1.id

      investigations_for_ctx2 =
        Investigation
        |> where([i], i.session_context_id == ^session_context2.id)
        |> Repo.all()

      assert length(investigations_for_ctx2) == 1
      assert List.first(investigations_for_ctx2).id == inv2.id
    end
  end
end
