defmodule AiDrift.Enterprise.DeploymentTest do
  use ExUnit.Case, async: true

  alias AiDrift.Enterprise.Deployment

  @valid_attrs %{
    policy_id: Ecto.UUID.generate(),
    environment: :production,
    rollout_strategy: :immediate,
    started_at: DateTime.utc_now()
  }

  describe "changeset/2" do
    test "valid attributes produce valid changeset" do
      changeset = Deployment.changeset(%Deployment{}, @valid_attrs)
      assert changeset.valid?
    end

    test "requires policy_id" do
      attrs = Map.delete(@valid_attrs, :policy_id)
      changeset = Deployment.changeset(%Deployment{}, attrs)
      refute changeset.valid?
    end

    test "requires environment" do
      attrs = Map.delete(@valid_attrs, :environment)
      changeset = Deployment.changeset(%Deployment{}, attrs)
      refute changeset.valid?
    end

    test "requires rollout_strategy" do
      attrs = Map.delete(@valid_attrs, :rollout_strategy)
      changeset = Deployment.changeset(%Deployment{}, attrs)
      refute changeset.valid?
    end

    test "accepts all valid environments" do
      for env <- [:development, :staging, :production] do
        attrs = %{@valid_attrs | environment: env}
        changeset = Deployment.changeset(%Deployment{}, attrs)
        assert changeset.valid?, "environment #{env} should be valid"
      end
    end

    test "accepts all valid rollout strategies" do
      for strategy <- [:immediate, :blue_green] do
        attrs = %{@valid_attrs | rollout_strategy: strategy}
        changeset = Deployment.changeset(%Deployment{}, attrs)
        assert changeset.valid?, "strategy #{strategy} should be valid"
      end
    end

    test "canary strategy requires canary_percentage" do
      attrs = %{@valid_attrs | rollout_strategy: :canary}
      changeset = Deployment.changeset(%Deployment{}, attrs)
      refute changeset.valid?
    end

    test "canary strategy with valid percentage" do
      attrs = Map.merge(@valid_attrs, %{rollout_strategy: :canary, canary_percentage: 10})
      changeset = Deployment.changeset(%Deployment{}, attrs)
      assert changeset.valid?
    end

    test "validates progress range 0-100" do
      attrs = Map.put(@valid_attrs, :progress, 101)
      changeset = Deployment.changeset(%Deployment{}, attrs)
      refute changeset.valid?
    end

    test "rollback requires target version and reason" do
      attrs = Map.merge(@valid_attrs, %{
        is_rollback: true,
        rollback_target_version: "1.0.0",
        rollback_reason: "Critical performance regression detected"
      })

      changeset = Deployment.changeset(%Deployment{}, attrs)
      assert changeset.valid?
    end

    test "rollback reason must be descriptive (min 10 chars)" do
      attrs = Map.merge(@valid_attrs, %{
        is_rollback: true,
        rollback_target_version: "1.0.0",
        rollback_reason: "short"
      })

      changeset = Deployment.changeset(%Deployment{}, attrs)
      refute changeset.valid?
    end
  end

  describe "duration/1" do
    test "calculates duration for completed deployment" do
      started = ~U[2026-02-23 10:00:00Z]
      completed = ~U[2026-02-23 10:05:30Z]

      deployment = %Deployment{started_at: started, completed_at: completed}
      assert Deployment.duration(deployment) == 330
    end

    test "returns nil for in-progress deployment" do
      deployment = %Deployment{started_at: DateTime.utc_now(), completed_at: nil}
      assert is_nil(Deployment.duration(deployment))
    end
  end

  describe "active?/1" do
    test "pending is active" do
      assert Deployment.active?(%Deployment{status: :pending})
    end

    test "in_progress is active" do
      assert Deployment.active?(%Deployment{status: :in_progress})
    end

    test "completed is not active" do
      refute Deployment.active?(%Deployment{status: :completed})
    end

    test "failed is not active" do
      refute Deployment.active?(%Deployment{status: :failed})
    end

    test "rolled_back is not active" do
      refute Deployment.active?(%Deployment{status: :rolled_back})
    end
  end

  describe "successful?/1" do
    test "completed is successful" do
      assert Deployment.successful?(%Deployment{status: :completed})
    end

    test "other statuses are not successful" do
      for status <- [:pending, :in_progress, :failed, :rolled_back] do
        refute Deployment.successful?(%Deployment{status: status})
      end
    end
  end

  describe "should_rollback?/1" do
    test "failed deployment triggers rollback" do
      deployment = %Deployment{status: :failed, health_metrics: %{}}
      assert Deployment.should_rollback?(deployment)
    end

    test "high error rate triggers rollback" do
      deployment = %Deployment{
        status: :in_progress,
        health_metrics: %{"metrics" => %{"error_rate" => 0.20}}
      }

      assert Deployment.should_rollback?(deployment)
    end

    test "healthy deployment does not trigger rollback" do
      deployment = %Deployment{
        status: :in_progress,
        health_metrics: %{"metrics" => %{"error_rate" => 0.01, "latency_p95" => 50, "throughput" => 100}}
      }

      refute Deployment.should_rollback?(deployment)
    end

    test "nil health metrics does not trigger rollback for active deployment" do
      deployment = %Deployment{status: :in_progress, health_metrics: nil}
      refute Deployment.should_rollback?(deployment)
    end
  end

  describe "summary/1" do
    test "returns complete summary map" do
      now = DateTime.utc_now()

      deployment = %Deployment{
        id: Ecto.UUID.generate(),
        environment: :production,
        rollout_strategy: :canary,
        status: :in_progress,
        progress: 25,
        is_rollback: false,
        health_metrics: nil,
        started_at: now,
        completed_at: nil
      }

      summary = Deployment.summary(deployment)
      assert summary.environment == :production
      assert summary.strategy == :canary
      assert summary.status == :in_progress
      assert summary.progress == 25
      assert summary.is_rollback == false
      assert summary.health_score == 100
      assert is_nil(summary.duration)
    end
  end

  describe "complete_deployment/1" do
    test "sets status to completed and progress to 100" do
      deployment = %Deployment{
        policy_id: Ecto.UUID.generate(),
        environment: :production,
        rollout_strategy: :immediate,
        status: :in_progress,
        started_at: DateTime.utc_now()
      }

      changeset = Deployment.complete_deployment(deployment)
      assert Ecto.Changeset.get_change(changeset, :status) == :completed
      assert Ecto.Changeset.get_change(changeset, :progress) == 100
      assert %DateTime{} = Ecto.Changeset.get_change(changeset, :completed_at)
    end
  end

  describe "fail_deployment/2" do
    test "sets status to failed with error message" do
      deployment = %Deployment{
        policy_id: Ecto.UUID.generate(),
        environment: :production,
        rollout_strategy: :immediate,
        status: :in_progress,
        started_at: DateTime.utc_now()
      }

      changeset = Deployment.fail_deployment(deployment, "Timeout exceeded")
      assert Ecto.Changeset.get_change(changeset, :status) == :failed
      assert Ecto.Changeset.get_change(changeset, :error_message) == "Timeout exceeded"
    end
  end
end
