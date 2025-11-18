defmodule Prismatic.SessionContextTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.SessionContext

  describe "create/3" do
    test "creates email investigation SessionContext" do
      assert {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      assert ctx.investigation_type == :email
      assert ctx.identifier == "test@example.com"
      assert ctx.status == :created
      assert ctx.progress_percentage == 0
      assert ctx.started_at != nil
      assert ctx.metadata == %{}
      assert ctx.tags == []
    end

    test "creates URL investigation with tags" do
      assert {:ok, ctx} =
               SessionContext.create(:url, "https://example.com", tags: ["phishing", "urgent"])

      assert ctx.investigation_type == :url
      assert ctx.tags == ["phishing", "urgent"]
    end

    test "creates with custom metadata" do
      metadata = %{priority: "high", source: "user_report"}

      assert {:ok, ctx} =
               SessionContext.create(:email, "test@example.com", metadata: metadata)

      assert ctx.metadata == metadata
    end

    test "creates domain investigation" do
      assert {:ok, ctx} = SessionContext.create(:domain, "example.com")
      assert ctx.investigation_type == :domain
      assert ctx.identifier == "example.com"
    end

    test "creates IP investigation" do
      assert {:ok, ctx} = SessionContext.create(:ip, "192.168.1.1")
      assert ctx.investigation_type == :ip
      assert ctx.identifier == "192.168.1.1"
    end

    test "creates phone investigation" do
      assert {:ok, ctx} = SessionContext.create(:phone, "+420123456789")
      assert ctx.investigation_type == :phone
      assert ctx.identifier == "+420123456789"
    end

    test "creates generic investigation" do
      assert {:ok, ctx} = SessionContext.create(:generic, "custom-identifier-123")
      assert ctx.investigation_type == :generic
      assert ctx.identifier == "custom-identifier-123"
    end

    test "validates email format" do
      assert {:error, changeset} = SessionContext.create(:email, "invalid-email")
      assert "invalid email format" in errors_on(changeset).identifier
    end

    test "validates URL format" do
      assert {:error, changeset} = SessionContext.create(:url, "not-a-url")
      assert "invalid URL format" in errors_on(changeset).identifier
    end

    test "allows http:// URLs" do
      assert {:ok, ctx} = SessionContext.create(:url, "http://example.com")
      assert ctx.identifier == "http://example.com"
    end

    test "allows https:// URLs" do
      assert {:ok, ctx} = SessionContext.create(:url, "https://example.com")
      assert ctx.identifier == "https://example.com"
    end
  end

  describe "get/1" do
    test "retrieves existing SessionContext" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:ok, retrieved} = SessionContext.get(ctx.id)
      assert retrieved.id == ctx.id
      assert retrieved.identifier == "test@example.com"
      assert retrieved.investigation_type == :email
    end

    test "returns error for non-existent ID" do
      fake_id = Ecto.UUID.generate()
      assert {:error, :not_found} = SessionContext.get(fake_id)
    end
  end

  describe "update/2" do
    test "updates SessionContext fields" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:ok, updated} = SessionContext.update(ctx, %{metadata: %{updated: true}})
      assert updated.metadata == %{updated: true}
    end

    test "updates status" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:ok, updated} = SessionContext.update(ctx, %{status: :running})
      assert updated.status == :running
    end

    test "updates mycelial state fields" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      ir_state = %{graph_snapshot: "snapshot-data"}
      assert {:ok, updated} = SessionContext.update(ctx, %{ir_state: ir_state})
      assert updated.ir_state == ir_state
    end

    test "updates multiple fields at once" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      attrs = %{
        status: :running,
        progress_percentage: 25,
        current_phase: "detection",
        metadata: %{priority: "high"}
      }

      assert {:ok, updated} = SessionContext.update(ctx, attrs)
      assert updated.status == :running
      assert updated.progress_percentage == 25
      assert updated.current_phase == "detection"
      assert updated.metadata == %{priority: "high"}
    end
  end

  describe "update_progress/3" do
    test "updates progress percentage and phase" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:ok, updated} = SessionContext.update_progress(ctx, 50, "detection")
      assert updated.progress_percentage == 50
      assert updated.current_phase == "detection"
      assert updated.status == :running
    end

    test "marks as completed when progress reaches 100" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:ok, updated} = SessionContext.update_progress(ctx, 100, "complete")
      assert updated.progress_percentage == 100
      assert updated.status == :completed
    end

    test "allows 0 progress" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:ok, updated} = SessionContext.update_progress(ctx, 0, "initializing")
      assert updated.progress_percentage == 0
      assert updated.current_phase == "initializing"
    end

    test "validates progress percentage range - too high" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:error, changeset} = SessionContext.update_progress(ctx, 150, "invalid")
      assert "must be less than or equal to 100" in errors_on(changeset).progress_percentage
    end

    test "validates progress percentage range - negative" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:error, changeset} = SessionContext.update_progress(ctx, -10, "invalid")

      assert "must be greater than or equal to 0" in errors_on(changeset).progress_percentage
    end
  end

  describe "fail/2" do
    test "marks SessionContext as failed with error message" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:ok, failed} = SessionContext.fail(ctx, "API timeout")
      assert failed.status == :failed
      assert failed.error_message == "API timeout"
      assert failed.completed_at != nil
    end

    test "preserves other fields when failing" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com", tags: ["test"])
      {:ok, ctx} = SessionContext.update_progress(ctx, 50, "detection")

      assert {:ok, failed} = SessionContext.fail(ctx, "Network error")
      assert failed.tags == ["test"]
      assert failed.progress_percentage == 50
      assert failed.current_phase == "detection"
    end
  end

  describe "complete/1" do
    test "marks SessionContext as completed successfully" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      assert {:ok, completed} = SessionContext.complete(ctx)
      assert completed.status == :completed
      assert completed.progress_percentage == 100
      assert completed.completed_at != nil
      assert completed.duration_ms != nil
    end

    test "calculates duration correctly" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      # Wait a bit to ensure measurable duration
      Process.sleep(100)

      assert {:ok, completed} = SessionContext.complete(ctx)
      assert completed.duration_ms >= 100
    end

    test "handles completion without started_at" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")
      # Manually remove started_at
      {:ok, ctx} = SessionContext.update(ctx, %{started_at: nil})

      assert {:ok, completed} = SessionContext.complete(ctx)
      assert completed.status == :completed
      assert completed.duration_ms == nil
    end
  end

  describe "add_artifact/2" do
    test "adds artifact to detection state" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      artifact = %{type: "email_breach", source: "haveibeenpwned", severity: "high"}
      assert {:ok, updated} = SessionContext.add_artifact(ctx, artifact)

      assert Map.has_key?(updated.detection_state, "artifacts")
      artifacts = updated.detection_state["artifacts"]
      assert is_list(artifacts)
      assert length(artifacts) == 1
      assert hd(artifacts) == artifact
    end

    test "appends multiple artifacts" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      artifact1 = %{type: "breach", source: "source1"}
      artifact2 = %{type: "reputation", source: "source2"}

      {:ok, ctx} = SessionContext.add_artifact(ctx, artifact1)
      {:ok, ctx} = SessionContext.add_artifact(ctx, artifact2)

      artifacts = ctx.detection_state["artifacts"]
      assert length(artifacts) == 2
      # Note: artifacts are prepended, so most recent is first
      assert hd(artifacts) == artifact2
    end
  end

  describe "add_signal/2" do
    test "adds signal to detection state" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      signal = %{type: "breach_detected", severity: "critical", timestamp: DateTime.utc_now()}
      assert {:ok, updated} = SessionContext.add_signal(ctx, signal)

      assert Map.has_key?(updated.detection_state, "signals")
      signals = updated.detection_state["signals"]
      assert is_list(signals)
      assert length(signals) == 1
      assert hd(signals) == signal
    end

    test "appends multiple signals" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      signal1 = %{type: "signal1", severity: "low"}
      signal2 = %{type: "signal2", severity: "high"}

      {:ok, ctx} = SessionContext.add_signal(ctx, signal1)
      {:ok, ctx} = SessionContext.add_signal(ctx, signal2)

      signals = ctx.detection_state["signals"]
      assert length(signals) == 2
      assert hd(signals) == signal2
    end
  end

  describe "list/1" do
    setup do
      {:ok, ctx1} = SessionContext.create(:email, "test1@example.com")
      {:ok, ctx2} = SessionContext.create(:url, "https://example.com")
      {:ok, ctx3} = SessionContext.create(:email, "test2@example.com", tags: ["urgent"])

      {:ok, ctx2} = SessionContext.update(ctx2, %{status: :running})

      %{ctx1: ctx1, ctx2: ctx2, ctx3: ctx3}
    end

    test "lists all SessionContexts", %{ctx1: ctx1, ctx2: ctx2, ctx3: ctx3} do
      contexts = SessionContext.list()
      assert length(contexts) >= 3

      ids = Enum.map(contexts, & &1.id)
      assert ctx1.id in ids
      assert ctx2.id in ids
      assert ctx3.id in ids
    end

    test "filters by investigation_type" do
      email_contexts = SessionContext.list(investigation_type: :email)
      assert length(email_contexts) >= 2
      assert Enum.all?(email_contexts, &(&1.investigation_type == :email))
    end

    test "filters by status" do
      running_contexts = SessionContext.list(status: :running)
      assert Enum.all?(running_contexts, &(&1.status == :running))
    end

    test "filters by tags" do
      urgent_contexts = SessionContext.list(tags: ["urgent"])
      assert Enum.any?(urgent_contexts, &("urgent" in &1.tags))
    end

    test "combines multiple filters" do
      contexts = SessionContext.list(investigation_type: :email, status: :created)
      assert Enum.all?(contexts, &(&1.investigation_type == :email and &1.status == :created))
    end

    test "returns empty list for no matches" do
      contexts = SessionContext.list(status: :timeout)
      assert contexts == [] or Enum.all?(contexts, &(&1.status == :timeout))
    end
  end

  describe "mycelial state management" do
    test "manages ir_state independently" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      ir_state = %{
        graph_snapshot: "snapshot-data",
        execution_state: %{step: 5, variables: %{x: 1}},
        saved_at: DateTime.utc_now()
      }

      {:ok, updated} = SessionContext.update(ctx, %{ir_state: ir_state})
      assert updated.ir_state == ir_state
      assert updated.detection_state == %{}
      assert updated.blackboard_state == %{}
    end

    test "manages detection_state independently" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      detection_state = %{
        active_detectors: ["email-intelligence", "osint-engines"],
        signal_buffer_size: 42,
        artifacts_collected: 15
      }

      {:ok, updated} = SessionContext.update(ctx, %{detection_state: detection_state})
      assert updated.detection_state == detection_state
      assert updated.ir_state == %{}
      assert updated.pipeline_state == %{}
    end

    test "manages blackboard_state independently" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      blackboard_state = %{
        memory_keys: ["investigation:#{ctx.id}"],
        query_cache: %{last_query: "email_breaches"},
        access_count: 12
      }

      {:ok, updated} = SessionContext.update(ctx, %{blackboard_state: blackboard_state})
      assert updated.blackboard_state == blackboard_state
      assert updated.ir_state == %{}
    end

    test "manages pipeline_state independently" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      pipeline_state = %{
        current_phase: "osint_collection",
        agents_active: ["osint-engines-specialist"],
        coordination_id: "coord-123"
      }

      {:ok, updated} = SessionContext.update(ctx, %{pipeline_state: pipeline_state})
      assert updated.pipeline_state == pipeline_state
      assert updated.detection_state == %{}
    end

    test "updates all mycelial states simultaneously" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      attrs = %{
        ir_state: %{step: 1},
        detection_state: %{detectors: ["email"]},
        blackboard_state: %{keys: ["key1"]},
        pipeline_state: %{phase: "init"}
      }

      {:ok, updated} = SessionContext.update(ctx, attrs)
      assert updated.ir_state == %{step: 1}
      assert updated.detection_state == %{detectors: ["email"]}
      assert updated.blackboard_state == %{keys: ["key1"]}
      assert updated.pipeline_state == %{phase: "init"}
    end
  end

  describe "edge cases" do
    test "handles empty tags list" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com", tags: [])
      assert ctx.tags == []
    end

    test "handles empty metadata map" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com", metadata: %{})
      assert ctx.metadata == %{}
    end

    test "handles large metadata" do
      large_metadata = %{
        data: String.duplicate("x", 10_000),
        nested: %{deep: %{structure: %{test: "value"}}}
      }

      assert {:ok, ctx} =
               SessionContext.create(:email, "test@example.com", metadata: large_metadata)

      assert {:ok, retrieved} = SessionContext.get(ctx.id)
      assert retrieved.metadata == large_metadata
    end

    test "handles many tags" do
      many_tags = Enum.map(1..100, &"tag_#{&1}")

      assert {:ok, ctx} = SessionContext.create(:email, "test@example.com", tags: many_tags)
      assert length(ctx.tags) == 100
    end

    test "handles complex mycelial state" do
      {:ok, ctx} = SessionContext.create(:email, "test@example.com")

      complex_state = %{
        level1: %{
          level2: %{
            level3: %{
              data: [1, 2, 3],
              nested_map: %{key: "value"}
            }
          }
        }
      }

      {:ok, updated} = SessionContext.update(ctx, %{ir_state: complex_state})
      assert updated.ir_state == complex_state
    end
  end
end
