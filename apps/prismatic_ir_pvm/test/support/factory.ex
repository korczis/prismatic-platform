defmodule PrismaticIrPvm.Factory do
  @moduledoc """
  ExMachina factory for generating test data.

  This module provides factories for all database schemas,
  making it easy to create test data with sensible defaults.

  ## Examples

      # Build without inserting to database
      tenant = build(:tenant)

      # Insert into database
      tenant = insert(:tenant)

      # With custom attributes
      tenant = insert(:tenant, name: "Acme Corp")

      # With associations
      user = insert(:user, tenant: tenant)
      workflow = insert(:ir_case, tenant: tenant, created_by: user)
  """

  use ExMachina.Ecto, repo: PrismaticIrPvm.Repo

  alias PrismaticIrPvm.Schemas.{Execution, IRCase, PVMProgram, Tenant, User, WorkflowVersion}

  @doc """
  Factory for Tenant schema.
  """
  def tenant_factory do
    %Tenant{
      name: sequence(:tenant_name, &"Tenant #{&1}"),
      settings: %{
        "max_workflows" => 100,
        "max_executions_per_workflow" => 1000
      }
    }
  end

  @doc """
  Factory for User schema.
  """
  def user_factory do
    %User{
      email: sequence(:email, &"user#{&1}@example.com"),
      role: "editor",
      tenant: build(:tenant)
    }
  end

  @doc """
  Factory for admin user.
  """
  def admin_user_factory do
    struct!(
      user_factory(),
      %{
        role: "admin",
        email: sequence(:admin_email, &"admin#{&1}@example.com")
      }
    )
  end

  @doc """
  Factory for viewer user.
  """
  def viewer_user_factory do
    struct!(
      user_factory(),
      %{
        role: "viewer",
        email: sequence(:viewer_email, &"viewer#{&1}@example.com")
      }
    )
  end

  @doc """
  Factory for IRCase (workflow) schema.
  """
  def ir_case_factory do
    tenant = build(:tenant)
    user = build(:user, tenant: tenant)

    %IRCase{
      case_id: sequence(:case_id, &"workflow-#{&1}"),
      description: "Test workflow for automated processing",
      nodes: [
        %{
          "id" => "n1",
          "kind" => "input",
          "op" => "receive_input",
          "inputs" => [],
          "outputs" => ["o1"]
        },
        %{
          "id" => "n2",
          "kind" => "transform",
          "op" => "process_data",
          "inputs" => ["o1"],
          "outputs" => ["o2"]
        },
        %{
          "id" => "n3",
          "kind" => "output",
          "op" => "send_output",
          "inputs" => ["o2"],
          "outputs" => []
        }
      ],
      edges: [
        %{
          "from" => "n1",
          "to" => "n2",
          "from_output" => "o1",
          "to_input" => "o1"
        },
        %{
          "from" => "n2",
          "to" => "n3",
          "from_output" => "o2",
          "to_input" => "o2"
        }
      ],
      outputs: ["o2"],
      constraints: %{
        "max_execution_time" => 3600,
        "max_memory_mb" => 512
      },
      metadata: %{
        "author" => "test_suite",
        "version" => "1.0.0",
        "tags" => ["test", "automated"]
      },
      version: 1,
      status: "active",
      tenant: tenant,
      created_by_user: user
    }
  end

  @doc """
  Factory for draft IRCase.
  """
  def draft_ir_case_factory do
    struct!(
      ir_case_factory(),
      %{
        status: "draft",
        case_id: sequence(:draft_case_id, &"draft-workflow-#{&1}")
      }
    )
  end

  @doc """
  Factory for archived IRCase.
  """
  def archived_ir_case_factory do
    struct!(
      ir_case_factory(),
      %{
        status: "archived",
        case_id: sequence(:archived_case_id, &"archived-workflow-#{&1}")
      }
    )
  end

  @doc """
  Factory for PVMProgram schema.
  """
  def pvm_program_factory do
    ir_case = build(:ir_case)

    %PVMProgram{
      program_id: sequence(:program_id, &"prog-#{&1}"),
      instructions: [
        %{"op" => "load", "register" => "r1", "value" => "input"},
        %{"op" => "call", "function" => "process", "args" => ["r1"], "result" => "r2"},
        %{"op" => "store", "register" => "r2", "output" => "result"},
        %{"op" => "halt"}
      ],
      compiler_version: "1.0.0",
      compiled_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        "compilation_time_ms" => 125,
        "optimization_level" => "O2",
        "instruction_count" => 4
      },
      ir_case: ir_case,
      tenant: ir_case.tenant
    }
  end

  @doc """
  Factory for Execution schema.
  """
  def execution_factory do
    pvm_program = build(:pvm_program)
    user = build(:user, tenant: pvm_program.tenant)

    %Execution{
      execution_id: sequence(:execution_id, &"exec-#{&1}"),
      status: "pending",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      runtime_state: %{
        "registers" => %{},
        "instruction_pointer" => 0,
        "stack" => [],
        "heap" => %{}
      },
      inputs: %{},
      outputs: %{},
      error: nil,
      audit_trail: [
        %{
          "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
          "event" => "execution_created",
          "details" => %{"user_id" => user.id}
        }
      ],
      program: pvm_program,
      started_by_user: user,
      tenant: pvm_program.tenant
    }
  end

  @doc """
  Factory for running Execution.
  """
  def running_execution_factory do
    struct!(
      execution_factory(),
      %{
        status: "running",
        runtime_state: %{
          "registers" => %{"r1" => "test_data"},
          "instruction_pointer" => 2,
          "stack" => ["val1", "val2"],
          "heap" => %{"key1" => "value1"}
        }
      }
    )
  end

  @doc """
  Factory for completed Execution.
  """
  def completed_execution_factory do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    started = DateTime.add(now, -3, :second)

    struct!(
      execution_factory(),
      %{
        status: "completed",
        started_at: started,
        completed_at: now,
        duration_ms: 3000,
        runtime_state: %{
          "registers" => %{"r2" => "result_data"},
          "instruction_pointer" => 4,
          "stack" => [],
          "heap" => %{}
        },
        outputs: %{
          "result" => "processed_data"
        },
        audit_trail: [
          %{
            "timestamp" => started |> DateTime.to_iso8601(),
            "event" => "execution_created"
          },
          %{
            "timestamp" => started |> DateTime.to_iso8601(),
            "event" => "execution_started"
          },
          %{
            "timestamp" => now |> DateTime.to_iso8601(),
            "event" => "execution_completed"
          }
        ]
      }
    )
  end

  @doc """
  Factory for failed Execution.
  """
  def failed_execution_factory do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    started = DateTime.add(now, -5, :second)

    struct!(
      execution_factory(),
      %{
        status: "failed",
        started_at: started,
        completed_at: now,
        duration_ms: 5000,
        error: "RuntimeError: Test error",
        audit_trail: [
          %{
            "timestamp" => started |> DateTime.to_iso8601(),
            "event" => "execution_created"
          },
          %{
            "timestamp" => started |> DateTime.to_iso8601(),
            "event" => "execution_started"
          },
          %{
            "timestamp" => now |> DateTime.to_iso8601(),
            "event" => "execution_failed",
            "error" => "RuntimeError: Test error"
          }
        ]
      }
    )
  end

  @doc """
  Factory for WorkflowVersion schema.
  """
  def workflow_version_factory do
    ir_case = build(:ir_case)
    user = build(:user, tenant: ir_case.tenant)

    %WorkflowVersion{
      version: 1,
      change_description: "Initial version",
      changes: %{
        "nodes" => ir_case.nodes,
        "edges" => ir_case.edges,
        "outputs" => ir_case.outputs,
        "constraints" => ir_case.constraints
      },
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      ir_case: ir_case,
      created_by_user: user
    }
  end

  @doc """
  Factory for updated WorkflowVersion.
  """
  def updated_workflow_version_factory do
    struct!(
      workflow_version_factory(),
      %{
        version_number: sequence(:version_number, & &1),
        description: sequence(:version_description, &"Version #{&1} update"),
        metadata: %{
          "change_type" => "update",
          "changes_summary" => "Added new nodes and updated constraints"
        }
      }
    )
  end
end
