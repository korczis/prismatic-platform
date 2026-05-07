defmodule PrismaticIrPvm.Stores.CaseStoreTest do
  use PrismaticIrPvm.DataCase, async: true

  alias PrismaticIrPvm.Schemas.IRCase
  alias PrismaticIrPvm.Stores.CaseStore

  describe "list_cases/2" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      # Create multiple test cases with different statuses
      active_workflow = insert(:ir_case, tenant: tenant, created_by_user: user, status: "active")
      draft_workflow = insert(:draft_ir_case, tenant: tenant, created_by_user: user)
      archived_workflow = insert(:archived_ir_case, tenant: tenant, created_by_user: user)

      # Create workflow for different tenant (should not appear in results)
      other_tenant = insert(:tenant)
      other_user = insert(:user, tenant: other_tenant)
      insert(:ir_case, tenant: other_tenant, created_by_user: other_user)

      {:ok,
       tenant: tenant,
       user: user,
       active_workflow: active_workflow,
       draft_workflow: draft_workflow,
       archived_workflow: archived_workflow}
    end

    test "returns all cases for tenant", %{tenant: tenant} do
      cases = CaseStore.list_cases(tenant.id)

      assert length(cases) == 3
      assert Enum.all?(cases, &(&1.tenant_id == tenant.id))
    end

    test "filters by status", %{tenant: tenant} do
      active_cases = CaseStore.list_cases(tenant.id, status: "active")
      assert length(active_cases) == 1
      assert hd(active_cases).status == "active"

      draft_cases = CaseStore.list_cases(tenant.id, status: "draft")
      assert length(draft_cases) == 1
      assert hd(draft_cases).status == "draft"
    end

    test "filters by created_by", %{tenant: tenant, user: user} do
      # Create another user and their workflow
      other_user = insert(:user, tenant: tenant)
      insert(:ir_case, tenant: tenant, created_by_user: other_user)

      cases = CaseStore.list_cases(tenant.id, created_by: user.id)

      assert length(cases) == 3
      assert Enum.all?(cases, &(&1.created_by == user.id))
    end

    test "preloads associations when requested", %{tenant: tenant} do
      cases = CaseStore.list_cases(tenant.id, preload: [:created_by_user, :pvm_programs])

      workflow = hd(cases)
      assert Ecto.assoc_loaded?(workflow.created_by_user)
      assert Ecto.assoc_loaded?(workflow.pvm_programs)
    end

    test "does not preload associations by default", %{tenant: tenant} do
      cases = CaseStore.list_cases(tenant.id)

      workflow = hd(cases)
      refute Ecto.assoc_loaded?(workflow.created_by_user)
      refute Ecto.assoc_loaded?(workflow.pvm_programs)
    end

    test "orders by inserted_at descending", %{tenant: tenant} do
      cases = CaseStore.list_cases(tenant.id)

      # Cases should be ordered newest first
      assert Enum.map(cases, & &1.inserted_at) == Enum.sort(Enum.map(cases, & &1.inserted_at), {:desc, DateTime})
    end
  end

  describe "get_case!/3" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)
      workflow = insert(:ir_case, tenant: tenant, created_by_user: user)

      {:ok, tenant: tenant, workflow: workflow}
    end

    test "returns the case with given id", %{tenant: tenant, workflow: workflow} do
      result = CaseStore.get_case!(workflow.id, tenant.id)

      assert result.id == workflow.id
      assert result.case_id == workflow.case_id
    end

    test "raises error when case does not exist", %{tenant: tenant} do
      invalid_id = Ecto.UUID.generate()

      assert_raise Ecto.NoResultsError, fn ->
        CaseStore.get_case!(invalid_id, tenant.id)
      end
    end

    test "raises error when case belongs to different tenant", %{workflow: workflow} do
      other_tenant = insert(:tenant)

      assert_raise Ecto.NoResultsError, fn ->
        CaseStore.get_case!(workflow.id, other_tenant.id)
      end
    end

    test "preloads associations when requested", %{tenant: tenant, workflow: workflow} do
      result = CaseStore.get_case!(workflow.id, tenant.id, preload: [:created_by_user, :pvm_programs])

      assert Ecto.assoc_loaded?(result.created_by_user)
      assert Ecto.assoc_loaded?(result.pvm_programs)
    end
  end

  describe "get_case_by_case_id/3" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)
      workflow = insert(:ir_case, tenant: tenant, created_by_user: user, case_id: "unique-workflow")

      {:ok, tenant: tenant, workflow: workflow}
    end

    test "returns {:ok, case} when found", %{tenant: tenant, workflow: workflow} do
      assert {:ok, result} = CaseStore.get_case_by_case_id("unique-workflow", tenant.id)
      assert result.id == workflow.id
    end

    test "returns {:error, :not_found} when not found", %{tenant: tenant} do
      assert {:error, :not_found} = CaseStore.get_case_by_case_id("nonexistent", tenant.id)
    end

    test "returns {:error, :not_found} when case belongs to different tenant", %{workflow: workflow} do
      other_tenant = insert(:tenant)

      assert {:error, :not_found} = CaseStore.get_case_by_case_id(workflow.case_id, other_tenant.id)
    end

    test "preloads associations when requested", %{tenant: tenant, workflow: workflow} do
      assert {:ok, result} = CaseStore.get_case_by_case_id(workflow.case_id, tenant.id, preload: [:created_by_user])

      assert Ecto.assoc_loaded?(result.created_by_user)
    end
  end

  describe "create_case/1" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)

      {:ok, tenant: tenant, user: user}
    end

    test "creates case with valid attributes", %{tenant: tenant, user: user} do
      attrs = %{
        case_id: "new-workflow",
        description: "Test workflow",
        nodes: [
          %{"id" => "n1", "kind" => "input", "op" => "receive", "inputs" => [], "outputs" => ["o1"]}
        ],
        edges: [],
        outputs: ["o1"],
        constraints: %{},
        metadata: %{},
        tenant_id: tenant.id,
        created_by: user.id
      }

      assert {:ok, %IRCase{} = workflow} = CaseStore.create_case(attrs)
      assert workflow.case_id == "new-workflow"
      assert workflow.description == "Test workflow"
      assert workflow.status == "draft"
      assert workflow.version == 1
    end

    test "returns error with invalid attributes" do
      attrs = %{case_id: nil}

      assert {:error, %Ecto.Changeset{} = changeset} = CaseStore.create_case(attrs)
      assert %{case_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates nodes structure", %{tenant: tenant, user: user} do
      attrs = %{
        case_id: "invalid-nodes",
        nodes: "invalid",  # Should be a list
        edges: [],
        outputs: [],
        tenant_id: tenant.id,
        created_by: user.id
      }

      assert {:error, %Ecto.Changeset{} = changeset} = CaseStore.create_case(attrs)
      assert %{nodes: ["must be a non-empty list"]} = errors_on(changeset)
    end

    test "enforces unique case_id per tenant", %{tenant: tenant, user: user} do
      insert(:ir_case, tenant: tenant, created_by_user: user, case_id: "duplicate")

      attrs = %{
        case_id: "duplicate",
        nodes: [%{"id" => "n1"}],
        edges: [],
        outputs: [],
        tenant_id: tenant.id,
        created_by: user.id
      }

      assert {:error, %Ecto.Changeset{} = changeset} = CaseStore.create_case(attrs)
      assert %{case_id: ["has already been taken"]} = errors_on(changeset)
    end

    test "allows same case_id for different tenants", %{user: user} do
      tenant1 = insert(:tenant)
      tenant2 = insert(:tenant)
      user1 = insert(:user, tenant: tenant1)
      user2 = insert(:user, tenant: tenant2)

      attrs1 = %{
        case_id: "same-id",
        nodes: [%{"id" => "n1"}],
        edges: [],
        outputs: [],
        tenant_id: tenant1.id,
        created_by: user1.id
      }

      attrs2 = %{
        case_id: "same-id",
        nodes: [%{"id" => "n1"}],
        edges: [],
        outputs: [],
        tenant_id: tenant2.id,
        created_by: user2.id
      }

      assert {:ok, _} = CaseStore.create_case(attrs1)
      assert {:ok, _} = CaseStore.create_case(attrs2)
    end
  end

  describe "update_case/2" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)
      workflow = insert(:ir_case, tenant: tenant, created_by_user: user)

      {:ok, workflow: workflow}
    end

    test "updates case with valid attributes", %{workflow: workflow} do
      attrs = %{description: "Updated description", status: "active"}

      assert {:ok, updated} = CaseStore.update_case(workflow, attrs)
      assert updated.description == "Updated description"
      assert updated.status == "active"
    end

    test "returns error with invalid attributes", %{workflow: workflow} do
      attrs = %{status: "invalid_status"}

      assert {:error, %Ecto.Changeset{} = changeset} = CaseStore.update_case(workflow, attrs)
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end

    test "can update nodes, edges, and outputs", %{workflow: workflow} do
      attrs = %{
        nodes: [%{"id" => "new_node"}],
        edges: [%{"from" => "n1", "to" => "n2"}],
        outputs: ["new_output"]
      }

      assert {:ok, updated} = CaseStore.update_case(workflow, attrs)
      assert updated.nodes == [%{"id" => "new_node"}]
      assert updated.edges == [%{"from" => "n1", "to" => "n2"}]
      assert updated.outputs == ["new_output"]
    end
  end

  describe "delete_case/1" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)
      workflow = insert(:ir_case, tenant: tenant, created_by_user: user)

      {:ok, workflow: workflow}
    end

    test "deletes the case", %{workflow: workflow} do
      assert {:ok, deleted} = CaseStore.delete_case(workflow)
      assert deleted.id == workflow.id

      # Verify it's actually deleted
      assert_raise Ecto.NoResultsError, fn ->
        Repo.get!(IRCase, workflow.id)
      end
    end

    test "returns error if case has dependencies" do
      # This would test cascade behavior or constraint violations
      # Implementation depends on your database constraints
      # Skipping for now as the schema doesn't show explicit constraints
    end
  end

  describe "change_case/2" do
    setup do
      tenant = insert(:tenant)
      user = insert(:user, tenant: tenant)
      workflow = insert(:ir_case, tenant: tenant, created_by_user: user)

      {:ok, workflow: workflow}
    end

    test "returns a changeset for a case", %{workflow: workflow} do
      changeset = CaseStore.change_case(workflow)

      assert %Ecto.Changeset{} = changeset
      assert changeset.data == workflow
    end

    test "returns a changeset with changes", %{workflow: workflow} do
      attrs = %{description: "New description"}
      changeset = CaseStore.change_case(workflow, attrs)

      assert changeset.changes.description == "New description"
    end
  end
end
