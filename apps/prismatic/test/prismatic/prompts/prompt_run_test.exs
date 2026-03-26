defmodule Prismatic.Prompts.PromptRunTest do
  @moduledoc """
  Tests for PromptRun schema - validates field mappings match prompt_runs DB table.

  Covers:
  - Schema field names match database columns
  - Changeset validations (required fields, status inclusion)
  - create_changeset/1 defaults (status, started_at)
  - complete_changeset/2 sets completed status and timestamp
  - error_changeset/2 sets error status and timestamp
  - calculate_latency/1 duration calculation
  """

  use ExUnit.Case, async: true

  alias Prismatic.Prompts.PromptRun

  # ---------------------------------------------------------------------------
  # Schema Structure
  # ---------------------------------------------------------------------------

  describe "schema fields" do
    test "has correct database field names matching prompt_runs table" do
      run = %PromptRun{}

      # Real DB columns (NOT virtual)
      assert Map.has_key?(run, :prompt_id)
      assert Map.has_key?(run, :executor_type)
      assert Map.has_key?(run, :executor_ref)
      assert Map.has_key?(run, :vars)
      assert Map.has_key?(run, :rendered_content)
      assert Map.has_key?(run, :status)
      assert Map.has_key?(run, :started_at)
      assert Map.has_key?(run, :completed_at)
      assert Map.has_key?(run, :duration_ms)
      assert Map.has_key?(run, :usage)
      assert Map.has_key?(run, :output)
      assert Map.has_key?(run, :error_message)
      assert Map.has_key?(run, :metadata)
    end

    test "does NOT have old mismatched field names" do
      run = %PromptRun{}

      # These were the old virtual/wrong fields that caused DB insert failures
      refute Map.has_key?(run, :prompt_version_id)
      refute Map.has_key?(run, :agent_id)
      refute Map.has_key?(run, :client_id)
      refute Map.has_key?(run, :params_used)
      refute Map.has_key?(run, :finished_at)
      refute Map.has_key?(run, :tokens_in)
      refute Map.has_key?(run, :tokens_out)
      refute Map.has_key?(run, :cost)
      refute Map.has_key?(run, :latency_ms)
      refute Map.has_key?(run, :prompt_name)
      refute Map.has_key?(run, :template)
      refute Map.has_key?(run, :result)
    end

    test "has correct default values" do
      run = %PromptRun{}

      assert run.vars == %{}
      assert run.status == "running"
      assert run.usage == %{}
      assert run.metadata == %{}
      assert is_nil(run.output)
      assert is_nil(run.rendered_content)
      assert is_nil(run.error_message)
      assert is_nil(run.duration_ms)
    end

    test "uses binary_id primary key" do
      assert PromptRun.__schema__(:primary_key) == [:id]
      assert PromptRun.__schema__(:type, :id) == :binary_id
    end
  end

  # ---------------------------------------------------------------------------
  # Changeset Validations
  # ---------------------------------------------------------------------------

  describe "changeset/2" do
    test "valid changeset with required fields" do
      changeset =
        PromptRun.changeset(%PromptRun{}, %{
          executor_type: "prompt_library",
          status: "running"
        })

      assert changeset.valid?
    end

    test "invalid without executor_type" do
      changeset =
        PromptRun.changeset(%PromptRun{}, %{
          status: "running"
        })

      refute changeset.valid?
      assert {:executor_type, _} = hd(changeset.errors)
    end

    test "invalid without status" do
      changeset =
        PromptRun.changeset(%PromptRun{}, %{
          executor_type: "prompt_library",
          status: nil
        })

      refute changeset.valid?
    end

    test "validates status inclusion" do
      for valid_status <- ~w(pending running ok completed error canceled failed) do
        changeset =
          PromptRun.changeset(%PromptRun{}, %{
            executor_type: "test",
            status: valid_status
          })

        assert changeset.valid?, "Expected status '#{valid_status}' to be valid"
      end
    end

    test "rejects invalid status" do
      changeset =
        PromptRun.changeset(%PromptRun{}, %{
          executor_type: "test",
          status: "invalid_status"
        })

      refute changeset.valid?
    end

    test "casts all fields correctly" do
      attrs = %{
        prompt_id: Ecto.UUID.generate(),
        executor_type: "prompt_library",
        executor_ref: "Test Prompt",
        vars: %{"name" => "Alice"},
        rendered_content: "Hello Alice",
        status: "completed",
        started_at: DateTime.utc_now() |> DateTime.truncate(:microsecond),
        completed_at: DateTime.utc_now() |> DateTime.truncate(:microsecond),
        duration_ms: 1500,
        usage: %{"input_tokens" => 100, "output_tokens" => 50},
        output: "Response text",
        error_message: nil,
        metadata: %{"provider" => "claude", "model" => "claude-opus-4-6"}
      }

      changeset = PromptRun.changeset(%PromptRun{}, attrs)
      assert changeset.valid?

      # Verify all changes were captured
      assert Ecto.Changeset.get_change(changeset, :executor_type) == "prompt_library"
      assert Ecto.Changeset.get_change(changeset, :executor_ref) == "Test Prompt"
      assert Ecto.Changeset.get_change(changeset, :vars) == %{"name" => "Alice"}
      assert Ecto.Changeset.get_change(changeset, :rendered_content) == "Hello Alice"
      assert Ecto.Changeset.get_change(changeset, :duration_ms) == 1500
      assert Ecto.Changeset.get_change(changeset, :output) == "Response text"
    end
  end

  # ---------------------------------------------------------------------------
  # Create Changeset
  # ---------------------------------------------------------------------------

  describe "create_changeset/1" do
    test "sets status to running" do
      changeset =
        PromptRun.create_changeset(%{
          executor_type: "prompt_library",
          executor_ref: "Test"
        })

      assert Ecto.Changeset.get_field(changeset, :status) == "running"
    end

    test "sets started_at timestamp" do
      changeset =
        PromptRun.create_changeset(%{
          executor_type: "prompt_library",
          executor_ref: "Test"
        })

      started_at = Ecto.Changeset.get_field(changeset, :started_at)
      assert %DateTime{} = started_at
      # Should be very recent (within last 5 seconds)
      diff = DateTime.diff(DateTime.utc_now(), started_at, :second)
      assert diff >= 0 and diff < 5
    end

    test "preserves provided attrs" do
      vars = %{"query" => "test"}

      changeset =
        PromptRun.create_changeset(%{
          executor_type: "prompt_library",
          executor_ref: "My Prompt",
          vars: vars,
          rendered_content: "resolved content"
        })

      assert Ecto.Changeset.get_field(changeset, :executor_ref) == "My Prompt"
      assert Ecto.Changeset.get_field(changeset, :vars) == vars
      assert Ecto.Changeset.get_field(changeset, :rendered_content) == "resolved content"
    end

    test "returns valid changeset" do
      changeset =
        PromptRun.create_changeset(%{
          executor_type: "prompt_library"
        })

      assert changeset.valid?
    end
  end

  # ---------------------------------------------------------------------------
  # Complete Changeset
  # ---------------------------------------------------------------------------

  describe "complete_changeset/2" do
    test "sets status to completed" do
      run = %PromptRun{id: Ecto.UUID.generate(), executor_type: "test", status: "running"}

      changeset =
        PromptRun.complete_changeset(run, %{
          output: "LLM response",
          duration_ms: 2000
        })

      assert Ecto.Changeset.get_field(changeset, :status) == "completed"
    end

    test "sets completed_at timestamp" do
      run = %PromptRun{id: Ecto.UUID.generate(), executor_type: "test", status: "running"}

      changeset = PromptRun.complete_changeset(run, %{output: "done"})

      completed_at = Ecto.Changeset.get_field(changeset, :completed_at)
      assert %DateTime{} = completed_at
    end

    test "updates output and duration" do
      run = %PromptRun{id: Ecto.UUID.generate(), executor_type: "test", status: "running"}

      changeset =
        PromptRun.complete_changeset(run, %{
          output: "The answer is 42",
          duration_ms: 3500,
          usage: %{"input_tokens" => 200, "output_tokens" => 10}
        })

      assert Ecto.Changeset.get_field(changeset, :output) == "The answer is 42"
      assert Ecto.Changeset.get_field(changeset, :duration_ms) == 3500

      assert Ecto.Changeset.get_field(changeset, :usage) == %{
               "input_tokens" => 200,
               "output_tokens" => 10
             }
    end
  end

  # ---------------------------------------------------------------------------
  # Error Changeset
  # ---------------------------------------------------------------------------

  describe "error_changeset/2" do
    test "sets status to error" do
      run = %PromptRun{id: Ecto.UUID.generate(), executor_type: "test", status: "running"}

      changeset =
        PromptRun.error_changeset(run, %{
          error_message: "Connection timeout"
        })

      assert Ecto.Changeset.get_field(changeset, :status) == "error"
    end

    test "sets completed_at timestamp" do
      run = %PromptRun{id: Ecto.UUID.generate(), executor_type: "test", status: "running"}

      changeset = PromptRun.error_changeset(run, %{error_message: "fail"})

      completed_at = Ecto.Changeset.get_field(changeset, :completed_at)
      assert %DateTime{} = completed_at
    end

    test "preserves error message" do
      run = %PromptRun{id: Ecto.UUID.generate(), executor_type: "test", status: "running"}

      changeset =
        PromptRun.error_changeset(run, %{
          error_message: "API rate limited"
        })

      assert Ecto.Changeset.get_field(changeset, :error_message) == "API rate limited"
    end
  end

  # ---------------------------------------------------------------------------
  # Calculate Latency
  # ---------------------------------------------------------------------------

  describe "calculate_latency/1" do
    test "calculates milliseconds between started_at and completed_at" do
      started = ~U[2026-03-22 10:00:00.000000Z]
      completed = ~U[2026-03-22 10:00:02.500000Z]

      run = %PromptRun{
        id: Ecto.UUID.generate(),
        executor_type: "test",
        started_at: started,
        completed_at: completed
      }

      assert PromptRun.calculate_latency(run) == 2500
    end

    test "returns 0 when started_at is nil" do
      run = %PromptRun{
        id: Ecto.UUID.generate(),
        executor_type: "test",
        started_at: nil,
        completed_at: DateTime.utc_now()
      }

      assert PromptRun.calculate_latency(run) == 0
    end

    test "returns 0 when completed_at is nil" do
      run = %PromptRun{
        id: Ecto.UUID.generate(),
        executor_type: "test",
        started_at: DateTime.utc_now(),
        completed_at: nil
      }

      assert PromptRun.calculate_latency(run) == 0
    end

    test "returns 0 for both nil" do
      run = %PromptRun{
        id: Ecto.UUID.generate(),
        executor_type: "test",
        started_at: nil,
        completed_at: nil
      }

      assert PromptRun.calculate_latency(run) == 0
    end
  end
end
