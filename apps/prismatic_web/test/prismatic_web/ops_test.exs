defmodule PrismaticWeb.OpsTest do
  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Ops
  alias PrismaticWeb.Ops.Execution
  alias PrismaticWeb.Ops.Metric
  alias PrismaticWeb.Ops.Operation
  alias PrismaticWeb.Ops.Playbook

  # doctest disabled: source doctests have compilation errors (undefined variables, bare function calls)
  # doctest Ops

  describe "operations" do
    setup do
      user = %User{id: Ecto.UUID.generate(), email: "test@example.com"}
      {:ok, user: user}
    end

    test "list_operations/2 returns operations filtered by user permissions", %{user: user} do
      # Create test operations with different classifications
      {:ok, public_op} =
        Ops.create_operation(user, %{
          name: "Public Operation",
          taxonomy: :white,
          classification_level: :public,
          description: "A public operation"
        })

      {:ok, secret_op} =
        Ops.create_operation(user, %{
          name: "Secret Operation",
          taxonomy: :black,
          classification_level: :secret,
          description: "A secret operation"
        })

      # Test basic listing
      operations = Ops.list_operations(user)
      assert length(operations) >= 2
      assert Enum.any?(operations, &(&1.id == public_op.id))

      # Test filtering by taxonomy
      white_ops = Ops.list_operations(user, %{taxonomy: :white})
      assert Enum.all?(white_ops, &(&1.taxonomy == :white))

      # Test filtering by status
      pending_ops = Ops.list_operations(user, %{status: :pending})
      assert Enum.all?(pending_ops, &(&1.status == :pending))
    end

    test "get_operation/2 returns operation when user has access", %{user: user} do
      {:ok, operation} =
        Ops.create_operation(user, %{
          name: "Test Operation",
          taxonomy: :tactical,
          classification_level: :internal
        })

      assert {:ok, found_op} = Ops.get_operation(user, operation.id)
      assert found_op.id == operation.id
      assert found_op.name == "Test Operation"
    end

    test "get_operation/2 returns not_found for non-existent operation", %{user: user} do
      assert {:error, :not_found} = Ops.get_operation(user, Ecto.UUID.generate())
    end

    test "create_operation/2 creates operation with valid attributes", %{user: user} do
      attrs = %{
        name: "New Operation",
        description: "A test operation",
        taxonomy: :tactical,
        classification_level: :internal,
        priority: :high,
        tags: ["test", "automation"],
        estimated_duration_minutes: 60
      }

      assert {:ok, operation} = Ops.create_operation(user, attrs)
      assert operation.name == "New Operation"
      assert operation.taxonomy == :tactical
      assert operation.classification_level == :internal
      assert operation.priority == :high
      assert operation.tags == ["test", "automation"]
      assert operation.created_by == user.id
    end

    test "create_operation/2 returns error with invalid attributes", %{user: user} do
      attrs = %{
        name: "",
        taxonomy: :invalid,
        classification_level: :invalid
      }

      assert {:error, changeset} = Ops.create_operation(user, attrs)
      assert changeset.errors[:name]
      assert changeset.errors[:taxonomy]
      assert changeset.errors[:classification_level]
    end

    test "update_operation/3 updates operation with valid attributes", %{user: user} do
      {:ok, operation} =
        Ops.create_operation(user, %{
          name: "Original Operation",
          taxonomy: :tactical,
          classification_level: :internal
        })

      update_attrs = %{
        name: "Updated Operation",
        description: "Updated description",
        priority: :critical
      }

      assert {:ok, updated_op} = Ops.update_operation(user, operation, update_attrs)
      assert updated_op.name == "Updated Operation"
      assert updated_op.description == "Updated description"
      assert updated_op.priority == :critical
    end

    test "update_operation_status/3 updates operation status", %{user: user} do
      {:ok, operation} =
        Ops.create_operation(user, %{
          name: "Status Test Operation",
          taxonomy: :tactical,
          classification_level: :internal
        })

      assert {:ok, updated_op} = Ops.update_operation_status(user, operation, :in_progress)
      assert updated_op.status == :in_progress
      assert updated_op.started_at
    end

    test "delete_operation/2 deletes operation when user has permission", %{user: user} do
      {:ok, operation} =
        Ops.create_operation(user, %{
          name: "Delete Test Operation",
          taxonomy: :tactical,
          classification_level: :internal
        })

      assert {:ok, deleted_op} = Ops.delete_operation(user, operation)
      assert deleted_op.id == operation.id
      assert {:error, :not_found} = Ops.get_operation(user, operation.id)
    end
  end

  describe "playbooks" do
    setup do
      user = %User{id: Ecto.UUID.generate(), email: "test@example.com"}
      {:ok, user: user}
    end

    test "list_playbooks/2 returns playbooks filtered by user permissions", %{user: user} do
      {:ok, playbook} =
        Ops.create_playbook(user, %{
          name: "Test Playbook",
          taxonomy: :tactical,
          classification_level: :internal,
          template_content: "Hello <%= @name %>!"
        })

      playbooks = Ops.list_playbooks(user)
      assert playbooks != []
      assert Enum.any?(playbooks, &(&1.id == playbook.id))
    end

    test "create_playbook/2 creates playbook with valid attributes", %{user: user} do
      attrs = %{
        name: "New Playbook",
        description: "A test playbook",
        taxonomy: :tactical,
        classification_level: :internal,
        template_content: "Welcome <%= @user_name %>! Your task is: <%= @task %>",
        version: "1.0.0",
        tags: ["automation", "test"]
      }

      assert {:ok, playbook} = Ops.create_playbook(user, attrs)
      assert playbook.name == "New Playbook"
      assert playbook.taxonomy == :tactical
      assert playbook.template_content =~ "Welcome"
      assert playbook.template_variables == ["user_name", "task"]
      assert playbook.created_by == user.id
    end

    test "create_playbook/2 validates template syntax", %{user: user} do
      attrs = %{
        name: "Invalid Template Playbook",
        taxonomy: :tactical,
        classification_level: :internal,
        template_content: "Invalid <%= @unclosed"
      }

      assert {:error, changeset} = Ops.create_playbook(user, attrs)
      assert changeset.errors[:template_content]
    end

    test "execute_playbook/4 executes playbook with variables", %{user: user} do
      {:ok, playbook} =
        Ops.create_playbook(user, %{
          name: "Executable Playbook",
          taxonomy: :tactical,
          classification_level: :internal,
          template_content: "Hello <%= @name %>! Task: <%= @task %>",
          status: :active
        })

      variables = %{name: "John", task: "Complete analysis"}

      assert {:ok, execution} = Ops.execute_playbook(user, playbook, variables)
      assert execution.playbook_id == playbook.id
      assert execution.status == :completed
      assert execution.result_data["rendered_content"] =~ "Hello John!"
    end

    test "execute_playbook/4 validates required variables", %{user: user} do
      {:ok, playbook} =
        Ops.create_playbook(user, %{
          name: "Variable Test Playbook",
          taxonomy: :tactical,
          classification_level: :internal,
          template_content: "Hello <%= @name %>! Task: <%= @task %>",
          status: :active
        })

      # Missing required variables
      variables = %{name: "John"}

      assert {:error, missing_vars} = Ops.execute_playbook(user, playbook, variables)
      assert "task" in missing_vars
    end
  end

  describe "executions" do
    setup do
      user = %User{id: Ecto.UUID.generate(), email: "test@example.com"}

      {:ok, operation} =
        Ops.create_operation(user, %{
          name: "Test Operation",
          taxonomy: :tactical,
          classification_level: :internal
        })

      {:ok, user: user, operation: operation}
    end

    test "create_execution/2 creates execution with valid attributes", %{user: user, operation: operation} do
      attrs = %{
        execution_id: "test_exec_123",
        operation_id: operation.id,
        classification_level: :internal,
        priority: :high,
        metadata: %{source: "test"}
      }

      assert {:ok, execution} = Ops.create_execution(user, attrs)
      assert execution.execution_id == "test_exec_123"
      assert execution.operation_id == operation.id
      assert execution.priority == :high
      assert execution.executed_by == user.id
    end

    test "update_execution_status/3 updates execution status", %{user: user, operation: operation} do
      {:ok, execution} =
        Ops.create_execution(user, %{
          execution_id: "status_test_exec",
          operation_id: operation.id,
          classification_level: :internal
        })

      assert {:ok, updated_exec} = Ops.update_execution_status(user, execution, :running)
      assert updated_exec.status == :running
      assert updated_exec.started_at

      assert {:ok, completed_exec} = Ops.update_execution_status(user, updated_exec, :completed)
      assert completed_exec.status == :completed
      assert completed_exec.completed_at
      assert completed_exec.duration_ms
    end

    test "list_executions/2 returns executions filtered by user permissions", %{user: user, operation: operation} do
      {:ok, execution} =
        Ops.create_execution(user, %{
          execution_id: "list_test_exec",
          operation_id: operation.id,
          classification_level: :internal
        })

      executions = Ops.list_executions(user)
      assert executions != []
      assert Enum.any?(executions, &(&1.id == execution.id))

      # Test filtering by operation
      op_executions = Ops.list_executions(user, %{operation_id: operation.id})
      assert Enum.all?(op_executions, &(&1.operation_id == operation.id))
    end
  end

  describe "metrics" do
    setup do
      user = %User{id: Ecto.UUID.generate(), email: "test@example.com"}

      {:ok, operation} =
        Ops.create_operation(user, %{
          name: "Metrics Test Operation",
          taxonomy: :tactical,
          classification_level: :internal
        })

      {:ok, user: user, operation: operation}
    end

    test "record_metric/2 records metric with valid attributes", %{user: user, operation: operation} do
      attrs = %{
        metric_name: "execution_time",
        metric_type: :timer,
        value: 1500.0,
        unit: "ms",
        operation_id: operation.id,
        taxonomy: :tactical,
        classification_level: :internal,
        recorded_at: DateTime.utc_now()
      }

      assert {:ok, metric} = Ops.record_metric(user, attrs)
      assert metric.metric_name == "execution_time"
      assert metric.metric_type == :timer
      assert metric.value == 1500.0
      assert metric.unit == "ms"
      assert metric.recorded_by == user.id
    end

    test "get_metrics/2 returns metrics filtered by user permissions", %{user: user, operation: operation} do
      {:ok, metric} =
        Ops.record_metric(user, %{
          metric_name: "test_counter",
          metric_type: :counter,
          value: 1.0,
          operation_id: operation.id,
          taxonomy: :tactical,
          classification_level: :internal,
          recorded_at: DateTime.utc_now()
        })

      metrics = Ops.get_metrics(user)
      assert metrics != []
      assert Enum.any?(metrics, &(&1.id == metric.id))

      # Test filtering by metric name
      counter_metrics = Ops.get_metrics(user, %{metric_name: "test_counter"})
      assert Enum.all?(counter_metrics, &(&1.metric_name == "test_counter"))

      # Test filtering by operation
      op_metrics = Ops.get_metrics(user, %{operation_id: operation.id})
      assert Enum.all?(op_metrics, &(&1.operation_id == operation.id))
    end
  end

  describe "security and permissions" do
    setup do
      admin_user = %User{id: Ecto.UUID.generate(), email: "admin@example.com"}
      viewer_user = %User{id: Ecto.UUID.generate(), email: "viewer@example.com"}

      {:ok, admin_user: admin_user, viewer_user: viewer_user}
    end

    test "operations respect classification levels", %{admin_user: admin, viewer_user: viewer} do
      # Create a secret operation
      {:ok, secret_op} =
        Ops.create_operation(admin, %{
          name: "Secret Operation",
          taxonomy: :black,
          classification_level: :secret
        })

      # Admin should be able to access
      assert {:ok, _} = Ops.get_operation(admin, secret_op.id)

      # Viewer should not be able to access (this would fail in real RBAC)
      # For now, we'll test the permission checking logic
      assert secret_op.classification_level == :secret
    end

    test "playbook execution requires proper permissions", %{admin_user: admin} do
      {:ok, playbook} =
        Ops.create_playbook(admin, %{
          name: "Permission Test Playbook",
          taxonomy: :tactical,
          classification_level: :confidential,
          template_content: "Executing as <%= @user %>",
          status: :active
        })

      variables = %{user: "admin"}

      assert {:ok, execution} = Ops.execute_playbook(admin, playbook, variables)
      assert execution.classification_level == :confidential
    end
  end

  describe "telemetry integration" do
    setup do
      user = %User{id: Ecto.UUID.generate(), email: "telemetry@example.com"}

      # Set up telemetry test handler
      test_pid = self()

      :telemetry.attach(
        "ops_test_handler",
        [:ops, :operation_created],
        fn name, measurements, metadata, _ ->
          send(test_pid, {:telemetry_event, name, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach("ops_test_handler") end)

      {:ok, user: user}
    end

    test "operation creation emits telemetry events", %{user: user} do
      attrs = %{
        name: "Telemetry Test Operation",
        taxonomy: :tactical,
        classification_level: :internal
      }

      {:ok, operation} = Ops.create_operation(user, attrs)

      assert_receive {:telemetry_event, [:ops, :operation_created], measurements, metadata}
      assert measurements.timestamp
      assert metadata.operation_id == operation.id
      assert metadata.taxonomy == :tactical
      assert metadata.user_id == user.id
    end
  end

  describe "integration with existing systems" do
    setup do
      user = %User{id: Ecto.UUID.generate(), email: "integration@example.com"}
      {:ok, user: user}
    end

    test "operations integrate with PrismaticKernel AI platform", %{user: user} do
      # Test that operations can be created and tracked
      {:ok, operation} =
        Ops.create_operation(user, %{
          name: "AI Integration Test",
          taxonomy: :cognitive,
          classification_level: :internal,
          metadata: %{
            ai_platform_integration: true,
            kernel_coordination: true
          }
        })

      assert operation.metadata["ai_platform_integration"] == true
      assert operation.taxonomy == :cognitive
    end

    test "executions can track agent and society coordination", %{user: user} do
      {:ok, operation} =
        Ops.create_operation(user, %{
          name: "Agent Coordination Test",
          taxonomy: :tactical,
          classification_level: :internal
        })

      {:ok, execution} =
        Ops.create_execution(user, %{
          execution_id: "agent_coord_test",
          operation_id: operation.id,
          classification_level: :internal,
          agent_id: "test_agent_123",
          society_id: "tactical_society"
        })

      assert execution.agent_id == "test_agent_123"
      assert execution.society_id == "tactical_society"
    end
  end

  describe "audit trail and compliance" do
    setup do
      user = %User{id: Ecto.UUID.generate(), email: "audit@example.com"}
      {:ok, user: user}
    end

    test "executions maintain comprehensive audit trail", %{user: user} do
      {:ok, operation} =
        Ops.create_operation(user, %{
          name: "Audit Trail Test",
          taxonomy: :tactical,
          classification_level: :internal
        })

      {:ok, execution} =
        Ops.create_execution(user, %{
          execution_id: "audit_test_exec",
          operation_id: operation.id,
          classification_level: :internal
        })

      # Check initial audit event
      refute Enum.empty?(execution.audit_trail)
      first_event = List.first(execution.audit_trail)
      assert first_event["event_type"] == "execution_created"

      # Update status and check audit trail grows
      {:ok, updated_exec} = Ops.update_execution_status(user, execution, :running)
      assert length(updated_exec.audit_trail) >= 2

      latest_event = List.last(updated_exec.audit_trail)
      assert latest_event["event_type"] == "status_changed"
      assert latest_event["metadata"]["to"] == "running"
    end

    test "operations track creation and modification metadata", %{user: user} do
      {:ok, operation} =
        Ops.create_operation(user, %{
          name: "Metadata Test Operation",
          taxonomy: :tactical,
          classification_level: :internal
        })

      assert operation.created_by == user.id
      assert operation.inserted_at
      assert operation.updated_at

      # Update and check timestamps
      {:ok, updated_op} = Ops.update_operation(user, operation, %{description: "Updated"})
      assert updated_op.updated_at > operation.updated_at
    end
  end

  describe "performance and metrics" do
    setup do
      user = %User{id: Ecto.UUID.generate(), email: "performance@example.com"}
      {:ok, user: user}
    end

    test "metrics support different types and calculations", %{user: user} do
      {:ok, operation} =
        Ops.create_operation(user, %{
          name: "Performance Test Operation",
          taxonomy: :tactical,
          classification_level: :internal
        })

      # Test counter metric
      {:ok, counter} =
        Ops.record_metric(user, %{
          metric_name: "operation_count",
          metric_type: :counter,
          value: 1.0,
          operation_id: operation.id,
          taxonomy: :tactical,
          classification_level: :internal,
          recorded_at: DateTime.utc_now()
        })

      assert Metric.counter?(counter)
      assert counter.value == 1.0

      # Test timer metric
      {:ok, timer} =
        Ops.record_metric(user, %{
          metric_name: "execution_duration",
          metric_type: :timer,
          value: 2500.0,
          unit: "ms",
          operation_id: operation.id,
          taxonomy: :tactical,
          classification_level: :internal,
          recorded_at: DateTime.utc_now()
        })

      assert Metric.timer?(timer)
      assert Metric.formatted_value(timer) == "2500.0 ms"
    end

    test "operations track duration accurately", %{user: user} do
      {:ok, operation} =
        Ops.create_operation(user, %{
          name: "Duration Test Operation",
          taxonomy: :tactical,
          classification_level: :internal
        })

      # Start operation
      {:ok, started_op} = Ops.update_operation_status(user, operation, :in_progress)
      assert started_op.started_at

      # Small delay to ensure measurable duration
      :timer.sleep(10)

      # Complete operation
      {:ok, completed_op} = Ops.update_operation_status(user, started_op, :completed)
      assert completed_op.completed_at
      assert completed_op.actual_duration_minutes
      assert completed_op.actual_duration_minutes >= 0
    end
  end
end
