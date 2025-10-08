defmodule PrismaticWeb.DeployTest do
  use PrismaticWeb.DataCase

  alias PrismaticWeb.Deploy

  describe "deployments" do
    test "create_deployment/1 creates a deployment with valid attributes" do
      attrs = %{
        deployment_id: "test-deploy-123",
        version: "v1.0.0",
        status: "in_progress",
        pipeline_id: "pipeline-456"
      }

      assert {:ok, deployment} = Deploy.create_deployment(attrs)
      assert deployment.deployment_id == "test-deploy-123"
      assert deployment.version == "v1.0.0"
      assert deployment.status == "in_progress"
      assert deployment.pipeline_id == "pipeline-456"
      assert deployment.started_at
    end

    test "create_deployment/1 returns error with invalid attributes" do
      attrs = %{
        deployment_id: "",
        version: "",
        status: "invalid_status"
      }

      assert {:error, changeset} = Deploy.create_deployment(attrs)
      assert changeset.errors[:deployment_id]
      assert changeset.errors[:version]
      assert changeset.errors[:status]
    end

    test "list_deployments/1 returns deployments ordered by started_at desc" do
      # Create test deployments
      {:ok, deployment1} =
        Deploy.create_deployment(%{
          deployment_id: "deploy-1",
          version: "v1.0.0",
          status: "success"
        })

      {:ok, deployment2} =
        Deploy.create_deployment(%{
          deployment_id: "deploy-2",
          version: "v1.1.0",
          status: "in_progress"
        })

      deployments = Deploy.list_deployments()

      assert length(deployments) >= 2
      # Most recent should be first
      assert hd(deployments).deployment_id == "deploy-2"
    end

    test "get_deployment_by_deployment_id/1 returns deployment when exists" do
      {:ok, deployment} =
        Deploy.create_deployment(%{
          deployment_id: "unique-deploy-123",
          version: "v2.0.0",
          status: "success"
        })

      found = Deploy.get_deployment_by_deployment_id("unique-deploy-123")
      assert found.id == deployment.id
      assert found.version == "v2.0.0"
    end

    test "get_deployment_by_deployment_id/1 returns nil when not exists" do
      assert Deploy.get_deployment_by_deployment_id("nonexistent") == nil
    end

    test "get_current_version/0 returns version of latest successful deployment" do
      # Create a successful deployment
      {:ok, _deployment} =
        Deploy.create_deployment(%{
          deployment_id: "success-deploy",
          version: "v3.0.0",
          status: "success"
        })

      # Update to mark as completed
      deployment = Deploy.get_deployment_by_deployment_id("success-deploy")

      {:ok, _updated} =
        Deploy.update_deployment(deployment, %{
          status: "success",
          completed_at: DateTime.utc_now()
        })

      assert Deploy.get_current_version() == "v3.0.0"
    end

    test "trigger_rollback/1 creates rollback for valid version" do
      # Create a successful deployment to rollback to
      {:ok, _deployment} =
        Deploy.create_deployment(%{
          deployment_id: "rollback-target",
          version: "v2.5.0",
          status: "success"
        })

      assert {:ok, rollback_id} = Deploy.trigger_rollback("v2.5.0")
      assert is_binary(rollback_id)
      assert String.starts_with?(rollback_id, "rollback_")
    end

    test "trigger_rollback/1 returns error for current version" do
      current_version = Deploy.get_current_version()
      assert {:error, "Cannot rollback to current version"} = Deploy.trigger_rollback(current_version)
    end

    test "get_pipeline_status/0 returns status information" do
      status = Deploy.get_pipeline_status()

      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :current_version)
      assert Map.has_key?(status, :last_deploy_time)
    end
  end
end
