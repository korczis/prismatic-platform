defmodule PrismaticCrisisIntelligence.AcademyIntegrationTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisisIntelligence.AcademyIntegration

  defp unique_name do
    :"test_academy_#{System.unique_integer([:positive])}"
  end

  defp start_integration(_context) do
    name = unique_name()
    {:ok, pid} = AcademyIntegration.start_link(name: name)
    %{server: name, pid: pid}
  end

  describe "start_link/1" do
    test "starts with default options" do
      name = unique_name()
      assert {:ok, pid} = AcademyIntegration.start_link(name: name)
      assert Process.alive?(pid)
    end

    test "starts with custom name" do
      name = unique_name()
      assert {:ok, pid} = AcademyIntegration.start_link(name: name)
      assert Process.whereis(name) == pid
    end

    test "returns error when already started with same name" do
      name = unique_name()
      {:ok, pid} = AcademyIntegration.start_link(name: name)
      assert {:error, {:already_started, ^pid}} = AcademyIntegration.start_link(name: name)
    end
  end

  describe "generate_recommendations/2 - cyber crisis" do
    setup :start_integration

    test "returns 4 recommendations for cyber crisis", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :cyber, severity: :high})

      assert length(recs) == 4
    end

    test "returns correct cyber topics", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :cyber, severity: :medium})

      topics = Enum.map(recs, & &1.topic)

      assert "threat-hunting" in topics
      assert "incident-response" in topics
      assert "security-analysis" in topics
      assert "malware-analysis" in topics
    end
  end

  describe "generate_recommendations/2 - financial crisis" do
    setup :start_integration

    test "returns 4 recommendations for financial crisis", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :financial, severity: :high})

      assert length(recs) == 4
    end

    test "returns correct financial topics", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :financial, severity: :low})

      topics = Enum.map(recs, & &1.topic)

      assert "risk-assessment" in topics
      assert "compliance" in topics
      assert "fraud-detection" in topics
      assert "financial-forensics" in topics
    end
  end

  describe "generate_recommendations/2 - operational crisis" do
    setup :start_integration

    test "returns 3 recommendations for operational crisis", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{
          type: :operational,
          severity: :medium
        })

      assert length(recs) == 3
    end

    test "returns correct operational topics", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :operational, severity: :high})

      topics = Enum.map(recs, & &1.topic)

      assert "crisis-management" in topics
      assert "business-continuity" in topics
      assert "communication" in topics
    end
  end

  describe "generate_recommendations/2 - security crisis" do
    setup :start_integration

    test "returns 3 recommendations for security crisis", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{
          type: :security,
          severity: :critical
        })

      assert length(recs) == 3
    end

    test "returns correct security topics", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :security, severity: :medium})

      topics = Enum.map(recs, & &1.topic)

      assert "threat-assessment" in topics
      assert "access-control" in topics
      assert "security-operations" in topics
    end
  end

  describe "generate_recommendations/2 - unknown crisis type" do
    setup :start_integration

    test "returns 3 general recommendations for unknown type", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :volcanic, severity: :high})

      assert length(recs) == 3
    end

    test "returns correct general topics for unknown type", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{
          type: :unknown_type,
          severity: :medium
        })

      topics = Enum.map(recs, & &1.topic)

      assert "general-crisis-management" in topics
      assert "decision-making" in topics
      assert "situational-awareness" in topics
    end

    test "defaults to :general type when type key is missing", %{server: server} do
      {:ok, recs} = AcademyIntegration.generate_recommendations(server, %{severity: :low})
      topics = Enum.map(recs, & &1.topic)

      assert "general-crisis-management" in topics
      assert "decision-making" in topics
      assert "situational-awareness" in topics
    end
  end

  describe "severity to difficulty mapping" do
    setup :start_integration

    test "critical severity maps to advanced difficulty", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :cyber, severity: :critical})

      assert Enum.all?(recs, fn r -> r.difficulty == :advanced end)
    end

    test "high severity maps to advanced difficulty", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :cyber, severity: :high})

      assert Enum.all?(recs, fn r -> r.difficulty == :advanced end)
    end

    test "medium severity maps to intermediate difficulty", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :cyber, severity: :medium})

      assert Enum.all?(recs, fn r -> r.difficulty == :intermediate end)
    end

    test "low severity maps to beginner difficulty", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :cyber, severity: :low})

      assert Enum.all?(recs, fn r -> r.difficulty == :beginner end)
    end

    test "unknown severity defaults to beginner difficulty", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{
          type: :cyber,
          severity: :unknown_level
        })

      assert Enum.all?(recs, fn r -> r.difficulty == :beginner end)
    end

    test "missing severity defaults to medium (intermediate)", %{server: server} do
      {:ok, recs} = AcademyIntegration.generate_recommendations(server, %{type: :cyber})
      assert Enum.all?(recs, fn r -> r.difficulty == :intermediate end)
    end
  end

  describe "recommendation fields" do
    setup :start_integration

    test "each recommendation has all required fields", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :cyber, severity: :high})

      for rec <- recs do
        assert Map.has_key?(rec, :id)
        assert Map.has_key?(rec, :topic)
        assert Map.has_key?(rec, :difficulty)
        assert Map.has_key?(rec, :crisis_type)
        assert Map.has_key?(rec, :relevance_score)
        assert Map.has_key?(rec, :created_at)
      end
    end

    test "id has rec- prefix", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :security, severity: :low})

      assert Enum.all?(recs, fn r -> String.starts_with?(r.id, "rec-") end)
    end

    test "crisis_type matches input type", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :financial, severity: :high})

      assert Enum.all?(recs, fn r -> r.crisis_type == :financial end)
    end

    test "relevance_score is in [0.7, 1.0) range", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :cyber, severity: :critical})

      for rec <- recs do
        assert rec.relevance_score >= 0.7
        assert rec.relevance_score < 1.0
      end
    end

    test "created_at is a DateTime", %{server: server} do
      {:ok, recs} =
        AcademyIntegration.generate_recommendations(server, %{type: :cyber, severity: :low})

      assert Enum.all?(recs, fn r ->
               %DateTime{} = r.created_at
               true
             end)
    end
  end

  describe "recommendation buffer bounding" do
    setup :start_integration

    test "buffer retains at most 100 old recommendations plus new batch", %{server: server} do
      # Generate 30 batches of 4 recommendations each (120 total)
      for _ <- 1..30 do
        AcademyIntegration.generate_recommendations(server, %{type: :cyber, severity: :high})
      end

      {:ok, status} = AcademyIntegration.get_status(server)

      # Last batch (4) + Enum.take(previous, 100) = 104 max
      assert status.total_recommendations <= 104
    end

    test "new recommendations are prepended to buffer", %{server: server} do
      AcademyIntegration.generate_recommendations(server, %{type: :cyber, severity: :high})
      {:ok, status_1} = AcademyIntegration.get_status(server)
      assert status_1.total_recommendations == 4

      AcademyIntegration.generate_recommendations(server, %{type: :financial, severity: :low})
      {:ok, status_2} = AcademyIntegration.get_status(server)
      assert status_2.total_recommendations == 8
    end
  end

  describe "create_exercise/2" do
    setup :start_integration

    test "returns exercise with correct structure", %{server: server} do
      {:ok, exercise} =
        AcademyIntegration.create_exercise(server, %{name: "Test Scenario", type: :cyber})

      assert Map.has_key?(exercise, :id)
      assert Map.has_key?(exercise, :title)
      assert Map.has_key?(exercise, :type)
      assert Map.has_key?(exercise, :objectives)
      assert Map.has_key?(exercise, :created_at)
    end

    test "exercise id has ex- prefix", %{server: server} do
      {:ok, exercise} = AcademyIntegration.create_exercise(server, %{name: "Test", type: :cyber})
      assert String.starts_with?(exercise.id, "ex-")
    end

    test "exercise title includes scenario name", %{server: server} do
      {:ok, exercise} =
        AcademyIntegration.create_exercise(server, %{name: "Ransomware Outbreak", type: :cyber})

      assert exercise.title == "Crisis Response: Ransomware Outbreak"
    end

    test "exercise title uses default name when missing", %{server: server} do
      {:ok, exercise} = AcademyIntegration.create_exercise(server, %{type: :cyber})
      assert exercise.title == "Crisis Response: Unknown Scenario"
    end

    test "exercise type defaults to :tabletop when type key is missing", %{server: server} do
      {:ok, exercise} = AcademyIntegration.create_exercise(server, %{name: "Test"})
      assert exercise.type == :tabletop
    end

    test "created_at is a DateTime", %{server: server} do
      {:ok, exercise} = AcademyIntegration.create_exercise(server, %{name: "Test", type: :cyber})
      assert %DateTime{} = exercise.created_at
    end
  end

  describe "create_exercise/2 - cyber objectives" do
    setup :start_integration

    test "cyber exercise has 5 objectives", %{server: server} do
      {:ok, exercise} =
        AcademyIntegration.create_exercise(server, %{name: "Cyber Attack", type: :cyber})

      assert length(exercise.objectives) == 5
    end

    test "cyber exercise includes threat containment and forensic objectives", %{server: server} do
      {:ok, exercise} =
        AcademyIntegration.create_exercise(server, %{name: "Cyber Attack", type: :cyber})

      assert "Identify crisis indicators" in exercise.objectives
      assert "Assess impact and scope" in exercise.objectives
      assert "Execute response protocol" in exercise.objectives
      assert "Contain threat vector" in exercise.objectives
      assert "Preserve forensic evidence" in exercise.objectives
    end
  end

  describe "create_exercise/2 - financial objectives" do
    setup :start_integration

    test "financial exercise has 5 objectives", %{server: server} do
      {:ok, exercise} =
        AcademyIntegration.create_exercise(server, %{name: "Market Crash", type: :financial})

      assert length(exercise.objectives) == 5
    end

    test "financial exercise includes financial exposure and regulator objectives", %{
      server: server
    } do
      {:ok, exercise} =
        AcademyIntegration.create_exercise(server, %{name: "Market Crash", type: :financial})

      assert "Identify crisis indicators" in exercise.objectives
      assert "Assess impact and scope" in exercise.objectives
      assert "Execute response protocol" in exercise.objectives
      assert "Quantify financial exposure" in exercise.objectives
      assert "Notify regulators" in exercise.objectives
    end
  end

  describe "create_exercise/2 - other type objectives" do
    setup :start_integration

    test "other type exercise has 4 objectives", %{server: server} do
      {:ok, exercise} =
        AcademyIntegration.create_exercise(server, %{name: "Generic", type: :operational})

      assert length(exercise.objectives) == 4
    end

    test "other type exercise includes stakeholder communication objective", %{server: server} do
      {:ok, exercise} =
        AcademyIntegration.create_exercise(server, %{name: "Generic", type: :operational})

      assert "Identify crisis indicators" in exercise.objectives
      assert "Coordinate stakeholder communication" in exercise.objectives
    end
  end

  describe "get_status/1" do
    setup :start_integration

    test "returns correct status map structure on fresh server", %{server: server} do
      {:ok, status} = AcademyIntegration.get_status(server)

      assert Map.has_key?(status, :total_recommendations)
      assert Map.has_key?(status, :exercises_generated)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "fresh server has zero counts", %{server: server} do
      {:ok, status} = AcademyIntegration.get_status(server)

      assert status.total_recommendations == 0
      assert status.exercises_generated == 0
    end

    test "exercises_generated increments with each create_exercise call", %{server: server} do
      AcademyIntegration.create_exercise(server, %{name: "Ex1", type: :cyber})
      {:ok, status_1} = AcademyIntegration.get_status(server)
      assert status_1.exercises_generated == 1

      AcademyIntegration.create_exercise(server, %{name: "Ex2", type: :financial})
      {:ok, status_2} = AcademyIntegration.get_status(server)
      assert status_2.exercises_generated == 2

      AcademyIntegration.create_exercise(server, %{name: "Ex3", type: :operational})
      {:ok, status_3} = AcademyIntegration.get_status(server)
      assert status_3.exercises_generated == 3
    end

    test "uptime_seconds is a non-negative integer", %{server: server} do
      {:ok, status} = AcademyIntegration.get_status(server)
      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
    end

    test "total_recommendations tracks accumulated recommendations", %{server: server} do
      AcademyIntegration.generate_recommendations(server, %{type: :cyber, severity: :high})
      {:ok, status} = AcademyIntegration.get_status(server)
      assert status.total_recommendations == 4

      AcademyIntegration.generate_recommendations(server, %{type: :security, severity: :low})
      {:ok, status_2} = AcademyIntegration.get_status(server)
      assert status_2.total_recommendations == 7
    end
  end

  describe "handle_info/2" do
    setup :start_integration

    test "unexpected messages do not crash the process", %{server: _server, pid: pid} do
      send(pid, :unexpected_message)
      send(pid, {:random, "data"})

      assert Process.alive?(pid)
    end
  end
end
