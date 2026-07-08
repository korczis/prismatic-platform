defmodule Prismatic.OrchestrationTest do
  # doctest  Prismatic.Orchestration
  # (broken: %{...} placeholder in @doc)

  use Prismatic.DataCase, async: true

  alias Prismatic.Orchestration
  alias Prismatic.OrchestrationFixtures

  describe "create_session/1" do
    test "creates session with valid email identifier" do
      params =
        OrchestrationFixtures.session_params(%{
          identifier: "test@example.com",
          identifier_type: :email
        })

      assert {:ok, session} = Orchestration.create_session(params)
      assert session.identifier == "test@example.com"
      assert session.identifier_type == "email"
      assert session.status == "initialized"
      assert session.session_id
    end

    test "creates session with valid IČO identifier" do
      params =
        OrchestrationFixtures.session_params(%{identifier: "12345678", identifier_type: :ico})

      assert {:ok, session} = Orchestration.create_session(params)
      assert session.identifier == "12345678"
      assert session.identifier_type == "ico"
    end

    test "creates session with all origin types" do
      for origin <- ["chatgpt", "cli", "web", "api"] do
        params =
          OrchestrationFixtures.session_params(%{
            identifier: "test-#{origin}@example.com",
            metadata: %{origin: origin}
          })

        assert {:ok, session} = Orchestration.create_session(params)
        assert session.metadata["origin"] == origin
      end
    end

    test "creates session with priority levels" do
      for priority <- [:low, :normal, :high, :urgent] do
        params =
          OrchestrationFixtures.session_params(%{
            identifier: "test-#{priority}@example.com",
            priority: priority
          })

        assert {:ok, session} = Orchestration.create_session(params)
        assert session.priority == Atom.to_string(priority)
      end
    end

    test "returns error for invalid params" do
      assert {:error, _changeset} = Orchestration.create_session(%{})
    end
  end

  describe "get_session/1" do
    test "returns session by ID" do
      session = OrchestrationFixtures.session_fixture()

      assert {:ok, found} = Orchestration.get_session(session.session_id)
      assert found.session_id == session.session_id
      assert found.identifier == session.identifier
    end

    test "returns not_found for invalid ID" do
      assert {:error, :not_found} = Orchestration.get_session(Ecto.UUID.generate())
    end
  end

  describe "list_sessions/1" do
    test "lists all sessions" do
      session1 = OrchestrationFixtures.session_fixture(%{identifier: "test1@example.com"})
      session2 = OrchestrationFixtures.session_fixture(%{identifier: "test2@example.com"})

      assert {:ok, sessions} = Orchestration.list_sessions()
      session_ids = Enum.map(sessions, & &1.session_id)
      assert session1.session_id in session_ids
      assert session2.session_id in session_ids
    end

    test "filters sessions by status" do
      _active = OrchestrationFixtures.session_fixture(%{status: :active})
      _pending = OrchestrationFixtures.session_fixture(%{status: :pending})

      assert {:ok, active_sessions} = Orchestration.list_sessions(status: :active)
      assert Enum.all?(active_sessions, &(&1.status == "active"))
    end

    test "filters sessions by priority" do
      _high = OrchestrationFixtures.session_fixture(%{priority: :high})
      _normal = OrchestrationFixtures.session_fixture(%{priority: :normal})

      assert {:ok, high_priority} = Orchestration.list_sessions(priority: :high)
      assert Enum.all?(high_priority, &(&1.priority == "high"))
    end

    test "limits results" do
      for i <- 1..5 do
        OrchestrationFixtures.session_fixture(%{identifier: "test#{i}@example.com"})
      end

      assert {:ok, sessions} = Orchestration.list_sessions(limit: 2)
      assert length(sessions) <= 2
    end
  end

  describe "start_job/1" do
    test "starts job for valid session" do
      session = OrchestrationFixtures.session_fixture()

      assert {:ok, job} = Orchestration.start_job(session.session_id)
      assert job.session_id == session.session_id
      assert job.status == "pending"
      assert job.job_id
    end

    test "returns error for invalid session ID" do
      assert {:error, :not_found} = Orchestration.start_job(Ecto.UUID.generate())
    end
  end

  describe "get_job_status/1" do
    test "returns job status by ID" do
      session = OrchestrationFixtures.session_fixture()
      job = OrchestrationFixtures.job_fixture(session.session_id)

      assert {:ok, status} = Orchestration.get_job_status(job.job_id)
      assert status.job_id == job.job_id
      assert status.status
      assert status.phase
      assert is_integer(status.completion_pct)
    end

    test "returns not_found for invalid job ID" do
      assert {:error, :not_found} = Orchestration.get_job_status(Ecto.UUID.generate())
    end
  end

  describe "list_artifacts/2" do
    test "lists artifacts for job" do
      workflow = OrchestrationFixtures.investigation_workflow_fixture()

      assert {:ok, artifacts} = Orchestration.list_artifacts(workflow.job.job_id)
      assert length(artifacts) == 2
      assert Enum.all?(artifacts, &(&1.job_id == workflow.job.job_id))
    end

    test "filters artifacts by type" do
      workflow = OrchestrationFixtures.investigation_workflow_fixture()

      assert {:ok, osint_artifacts} =
               Orchestration.list_artifacts(workflow.job.job_id, artifact_type: :osint_data)

      assert Enum.all?(osint_artifacts, &(&1.type == "osint_data"))

      assert {:ok, analysis_artifacts} =
               Orchestration.list_artifacts(workflow.job.job_id, artifact_type: :analysis)

      assert Enum.all?(analysis_artifacts, &(&1.type == "analysis"))
    end

    test "returns empty list for job with no artifacts" do
      session = OrchestrationFixtures.session_fixture()
      job = OrchestrationFixtures.job_fixture(session.session_id)

      assert {:ok, []} = Orchestration.list_artifacts(job.job_id)
    end
  end

  describe "get_report/1" do
    test "returns report for completed job" do
      workflow = OrchestrationFixtures.investigation_workflow_fixture()

      assert {:ok, report} = Orchestration.get_report(workflow.job.job_id)
      assert report.job_id == workflow.job.job_id
      assert report.summary
      assert is_list(report.sources)
      assert is_float(report.confidence_score)
    end

    test "returns not_found for job without report" do
      session = OrchestrationFixtures.session_fixture()
      job = OrchestrationFixtures.job_fixture(session.session_id)

      assert {:error, :not_found} = Orchestration.get_report(job.job_id)
    end
  end

  describe "execute_command/2" do
    test "executes czech_ico_network command" do
      params =
        OrchestrationFixtures.command_params("czech_ico_network", %{
          identifier: "12345678"
        })

      assert {:ok, result} = Orchestration.execute_command("czech_ico_network", params)
      assert result.job_id
      assert result.session_id
      assert result.status == "pending"
    end

    test "executes email_osint command" do
      params =
        OrchestrationFixtures.command_params("email_osint", %{
          identifier: "test@example.com"
        })

      assert {:ok, result} = Orchestration.execute_command("email_osint", params)
      assert result.job_id
      assert result.session_id
    end

    test "executes google_hacking command" do
      params =
        OrchestrationFixtures.command_params("google_hacking", %{
          identifier: "example.com"
        })

      assert {:ok, result} = Orchestration.execute_command("google_hacking", params)
      assert result.job_id
      assert result.session_id
    end

    test "returns error for unknown command" do
      assert {:error, :unknown_command} = Orchestration.execute_command("invalid_command", %{})
    end
  end

  describe "list_commands/1" do
    test "lists commands for email identifier" do
      assert {:ok, commands} = Orchestration.list_commands(:email)
      assert length(commands) == 1
      assert Enum.any?(commands, &(&1.name == "email_osint"))
    end

    test "lists commands for ico identifier" do
      assert {:ok, commands} = Orchestration.list_commands(:ico)
      assert length(commands) == 1
      assert Enum.any?(commands, &(&1.name == "czech_ico_network"))
    end

    test "lists commands for domain identifier" do
      assert {:ok, commands} = Orchestration.list_commands(:domain)
      assert length(commands) == 1
      assert Enum.any?(commands, &(&1.name == "google_hacking"))
    end

    test "returns empty list for unsupported identifier type" do
      assert {:ok, []} = Orchestration.list_commands(:unsupported)
    end
  end

  describe "health_check/0" do
    test "returns healthy status" do
      assert {:ok, health} = Orchestration.health_check()
      assert health.status == "healthy"
      assert is_map(health.subsystems)
    end
  end
end
