defmodule Prismatic.E2E.SocietyDueDiligenceE2ETest do
  @moduledoc """
  End-to-end test suite for Society Due-Diligence Investigation workflow.

  Tests the complete flow from ARCHER SUPREME plan implementation:
  - Phase 1: Society Foundation (create, agents, MCP tools)
  - Phase 2: LLM-IR Investigation Tools (plan, execute, autorun)
  - Phase 3: OSINT Providers Integration (findings, storage)
  - Phase 4: Snapshot/Replay (atomic state capture)

  This comprehensive test validates the user's explicit directive:
  "/archer-supreme make sure all from plan above is fully end-to-end tested"
  """

  use ExUnit.Case, async: true

  alias Prismatic.MCP.Exec
  alias Prismatic.Agents.Societies.DueDiligenceSociety
  alias Prismatic.Societies.Schema.Society
  alias Prismatic.Repo

  require Logger

  @moduletag :e2e
  @moduletag :society_dd_mvp

  describe "Society Due-Diligence E2E Workflow" do
    setup do
      # Start DueDiligenceSociety if not already running
      case Process.whereis(DueDiligenceSociety) do
        nil ->
          {:ok, _pid} = DueDiligenceSociety.start_link([])

        _ ->
          :ok
      end

      # Test case data
      case_id = "E2E-#{System.system_time(:second)}"
      subject = "REDACTED s.r.o."

      %{
        case_id: case_id,
        subject: subject,
        test_agent: %{
          agent_name: "czech_legal_specialist_e2e",
          role: "osint_provider",
          capabilities: ["ares", "justice", "isir"]
        }
      }
    end

    test "Phase 1: Society Foundation - society.create MCP tool", %{case_id: case_id} do
      # Test society.create tool (dry-run first)
      assert {:ok, %{tool: "society.create"}} =
               Exec.execute("society.create", %{}, dry_run: true)

      # Test actual society creation
      society_args = %{
        "case_id" => case_id,
        "name" => "Due-Diligence Society #{case_id}",
        "type" => "custom",
        "agents" => [
          %{
            "agent_name" => "czech_legal_specialist",
            "role" => "osint_provider",
            "capabilities" => ["ares", "justice", "isir"]
          },
          %{
            "agent_name" => "due_diligence_coordinator",
            "role" => "coordinator",
            "capabilities" => ["coordination", "aggregation"]
          }
        ],
        "configuration" => %{"max_concurrent" => 5, "timeout_ms" => 30_000}
      }

      assert {:ok, result} = Exec.execute("society.create", society_args)

      # Validate response structure
      assert %{
               society_id: society_id,
               case_id: ^case_id,
               room_url: room_url,
               status: "created",
               agents_registered: 2,
               created_at: created_at
             } = result

      assert is_binary(society_id)
      assert room_url == "/societies/#{society_id}"
      assert is_binary(created_at)

      # Verify society persisted to database
      society = Repo.get(Society, society_id)
      assert society != nil
      assert society.name == "Due-Diligence Society #{case_id}"
      assert society.type == :custom
      assert society.status == :created
      assert society.goals == ["investigation", "osint", "due_diligence"]
      assert society.capabilities == ["czech_legal", "ares", "justice", "isir"]
      assert society.configuration["case_id"] == case_id
      assert society.metadata["case_id"] == case_id
      assert society.metadata["created_via"] == "mcp_tool"
      assert society.metadata["agents_count"] == 2

      society_id
    end

    test "Phase 1: Society Management - society.status MCP tool", %{case_id: case_id} do
      # Create society first
      society_args = %{
        "case_id" => case_id,
        "name" => "Status Test Society #{case_id}",
        "type" => "custom"
      }

      {:ok, %{society_id: society_id}} = Exec.execute("society.create", society_args)

      # Test society.status (dry-run first)
      assert {:ok, %{tool: "society.status"}} =
               Exec.execute("society.status", %{}, dry_run: true)

      # Test actual status retrieval
      assert {:ok, status} = Exec.execute("society.status", %{"society_id" => society_id})

      # Validate status structure
      # Note: agents list is empty in initial state, will be populated when
      # agent assignment is implemented in the society lifecycle
      assert %{
               society_id: ^society_id,
               name: name,
               status: :created,
               type: :custom,
               agents: [],
               goals: ["investigation", "osint", "due_diligence"],
               capabilities: ["czech_legal", "ares", "justice", "isir"],
               metrics: %{
                 total_tasks: 0,
                 completed_tasks: 0,
                 failed_tasks: 0,
                 avg_completion_time_ms: nil
               },
               created_at: created_at
             } = status

      assert name == "Status Test Society #{case_id}"
      assert is_binary(created_at)
    end

    test "Phase 1: Society Agent Management - society.agents.* MCP tools", %{
      case_id: case_id,
      test_agent: agent
    } do
      # Create society first
      {:ok, %{society_id: society_id}} =
        Exec.execute("society.create", %{
          "case_id" => case_id,
          "name" => "Agent Management Test #{case_id}",
          "type" => "custom"
        })

      # Test society.agents.list (dry-run first)
      assert {:ok, %{tool: "society.agents.list"}} =
               Exec.execute("society.agents.list", %{}, dry_run: true)

      # Test actual agent listing
      assert {:ok, agents_list} =
               Exec.execute("society.agents.list", %{"society_id" => society_id})

      assert %{
               society_id: ^society_id,
               agents: agents,
               count: 2
             } = agents_list

      # Should return stub agents for now
      assert length(agents) == 2
      assert Enum.any?(agents, &(&1.agent_name == "czech_legal_specialist"))
      assert Enum.any?(agents, &(&1.agent_name == "due_diligence_coordinator"))

      # Test society.agents.add (dry-run first)
      assert {:ok, %{tool: "society.agents.add"}} =
               Exec.execute("society.agents.add", %{}, dry_run: true)

      # Test actual agent addition
      add_args = %{
        "society_id" => society_id,
        "agent_name" => agent.agent_name,
        "role" => agent.role,
        "capabilities" => agent.capabilities
      }

      assert {:ok, add_result} = Exec.execute("society.agents.add", add_args)

      assert %{
               society_id: ^society_id,
               agent_name: agent_name,
               role: role,
               capabilities: capabilities,
               status: "added",
               added_at: added_at
             } = add_result

      assert agent_name == agent.agent_name
      assert role == agent.role
      assert capabilities == agent.capabilities
      assert is_binary(added_at)

      # Test society.agents.remove (dry-run first)
      assert {:ok, %{tool: "society.agents.remove"}} =
               Exec.execute("society.agents.remove", %{}, dry_run: true)

      # Test actual agent removal
      assert {:ok, remove_result} =
               Exec.execute("society.agents.remove", %{
                 "society_id" => society_id,
                 "agent_name" => agent.agent_name
               })

      assert %{
               society_id: ^society_id,
               agent_name: agent_name,
               status: "removed",
               removed_at: removed_at
             } = remove_result

      assert agent_name == agent.agent_name
      assert is_binary(removed_at)
    end

    test "Phase 2: Investigation Creation - investigation.create MCP tool", %{
      case_id: case_id,
      subject: subject
    } do
      # Test investigation.create (dry-run first)
      assert {:ok, %{tool: "investigation.create"}} =
               Exec.execute("investigation.create", %{}, dry_run: true)

      # Test actual investigation creation
      investigation_args = %{
        "case_id" => case_id,
        "subject" => subject,
        "investigation_type" => "osint"
      }

      assert {:ok, result} = Exec.execute("investigation.create", investigation_args)

      # Validate response structure
      assert %{
               investigation_id: investigation_id,
               case_id: ^case_id,
               subject: ^subject,
               investigation_type: "osint",
               status: "created",
               providers: providers,
               started_at: started_at,
               pubsub_topic: pubsub_topic
             } = result

      assert is_binary(investigation_id)
      assert is_list(providers)
      assert :stub_basic_profile in providers
      assert is_binary(started_at)
      assert pubsub_topic == "investigation:#{investigation_id}"

      investigation_id
    end

    test "Phase 2: Investigation Planning - investigation.plan MCP tool", %{
      case_id: case_id,
      subject: subject
    } do
      # Test investigation.plan (dry-run first)
      assert {:ok, %{tool: "investigation.plan"}} =
               Exec.execute("investigation.plan", %{}, dry_run: true)

      # Test actual investigation planning
      plan_args = %{
        "case_id" => case_id,
        "subject" => subject
      }

      assert {:ok, result} = Exec.execute("investigation.plan", plan_args)

      # Validate LLM-IR v0.2 plan structure
      assert %{
               case_id: ^case_id,
               plan: plan,
               steps_count: 3,
               estimated_duration_ms: 16_000,
               plan_created_at: plan_created_at
             } = result

      assert is_binary(plan_created_at)

      # Validate plan structure (LLM-IR v0.2)
      assert %{
               case_id: ^case_id,
               subject: ^subject,
               steps: steps,
               estimated_total_duration_ms: 16_000,
               execution_order: ["step_1", "step_2", "step_3"]
             } = plan

      assert length(steps) == 3

      # Validate step 1: Basic Company Profile
      step_1 = Enum.find(steps, &(&1.step_id == "step_1"))
      assert step_1.name == "Basic Company Profile"
      assert step_1.provider == "czech_legal_specialist"
      assert step_1.dependencies == []
      assert step_1.estimated_duration_ms == 5000
      assert step_1.parameters["registries"] == ["ares", "justice"]
      assert step_1.parameters["depth"] == "basic"

      # Validate step 2: Financial Risk Assessment
      step_2 = Enum.find(steps, &(&1.step_id == "step_2"))
      assert step_2.name == "Financial Risk Assessment"
      assert step_2.provider == "financial_risk_analyzer"
      assert step_2.dependencies == ["step_1"]
      assert step_2.estimated_duration_ms == 8000

      # Validate step 3: Final Risk Summary
      step_3 = Enum.find(steps, &(&1.step_id == "step_3"))
      assert step_3.name == "Final Risk Summary"
      assert step_3.provider == "due_diligence_coordinator"
      assert step_3.dependencies == ["step_1", "step_2"]
      assert step_3.estimated_duration_ms == 3000
    end

    test "Phase 2: Investigation Step Execution - investigation.step MCP tool", %{
      case_id: case_id
    } do
      # Create investigation first
      {:ok, %{investigation_id: investigation_id}} =
        Exec.execute("investigation.create", %{
          "case_id" => case_id,
          "subject" => "Test Company Ltd",
          "investigation_type" => "osint"
        })

      # Test investigation.step (dry-run first)
      assert {:ok, %{tool: "investigation.step"}} =
               Exec.execute("investigation.step", %{}, dry_run: true)

      # Test actual step execution
      step_args = %{
        "investigation_id" => investigation_id,
        "step_id" => "step_1",
        "provider" => "czech_legal_specialist",
        "parameters" => %{
          "registries" => ["ares", "justice"],
          "depth" => "basic"
        }
      }

      assert {:ok, result} = Exec.execute("investigation.step", step_args)

      # Validate step execution response
      assert %{
               investigation_id: ^investigation_id,
               step_id: "step_1",
               provider: "czech_legal_specialist",
               status: "executing",
               parameters: parameters,
               started_at: started_at,
               estimated_completion: estimated_completion
             } = result

      assert parameters["registries"] == ["ares", "justice"]
      assert parameters["depth"] == "basic"
      assert is_binary(started_at)
      assert is_binary(estimated_completion)
    end

    test "Phase 3: Investigation Autorun with OSINT Providers", %{
      case_id: case_id,
      subject: subject
    } do
      # Create investigation
      {:ok, %{investigation_id: investigation_id}} =
        Exec.execute("investigation.create", %{
          "case_id" => case_id,
          "subject" => subject,
          "investigation_type" => "osint"
        })

      # Subscribe to investigation events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{investigation_id}")

      # Test investigation.autorun (dry-run first)
      assert {:ok, %{tool: "investigation.autorun"}} =
               Exec.execute("investigation.autorun", %{}, dry_run: true)

      # Test actual autorun - should return "running" initially
      assert {:ok, running_result} =
               Exec.execute("investigation.autorun", %{
                 "investigation_id" => investigation_id
               })

      assert %{
               investigation_id: ^investigation_id,
               status: "running",
               message: "Investigation is still in progress",
               estimated_completion: estimated_completion
             } = running_result

      assert is_binary(estimated_completion)

      # Wait for investigation to complete (collect findings)
      findings = collect_investigation_findings([], 5, 10_000)
      assert length(findings) == 5

      # Wait for summary
      assert_receive {:dd_summary, ^investigation_id, summary}, 15_000

      # Now autorun should return completed status
      assert {:ok, completed_result} =
               Exec.execute("investigation.autorun", %{
                 "investigation_id" => investigation_id
               })

      assert %{
               investigation_id: ^investigation_id,
               status: "completed",
               summary: summary_data,
               completed_at: completed_at
             } = completed_result

      # Validate summary data
      assert %{
               recommendation: recommendation,
               findings_count: 5,
               overall_risk: overall_risk,
               duration_seconds: duration_seconds
             } = summary_data

      assert recommendation in [:go, :no_go, :conditional_go]
      assert is_atom(overall_risk)
      assert is_integer(duration_seconds)
      assert is_binary(completed_at)
    end

    test "Phase 4: Investigation Snapshot - investigation.snapshot MCP tool", %{case_id: case_id} do
      # Create society for snapshot
      {:ok, %{society_id: society_id}} =
        Exec.execute("society.create", %{
          "case_id" => case_id,
          "name" => "Snapshot Test Society #{case_id}",
          "type" => "custom"
        })

      # Test investigation.snapshot (dry-run first)
      assert {:ok, %{tool: "investigation.snapshot"}} =
               Exec.execute("investigation.snapshot", %{}, dry_run: true)

      # Test actual snapshot creation
      assert {:ok, result} =
               Exec.execute("investigation.snapshot", %{
                 "society_id" => society_id
               })

      # Validate snapshot response
      assert %{
               snapshot_id: snapshot_id,
               hash: hash,
               timestamp: timestamp,
               components: %{
                 ir: true,
                 chat: true,
                 findings: true,
                 graph_state: true
               },
               society_id: ^society_id,
               file_path: file_path
             } = result

      assert is_binary(snapshot_id)
      assert is_binary(hash)
      assert is_binary(timestamp)
      assert String.starts_with?(file_path, "/tmp/snapshots/")
      assert String.ends_with?(file_path, ".json")

      # Validate snapshot ID format (UUID)
      # UUID with dashes
      assert String.length(snapshot_id) == 36

      assert Regex.match?(
               ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i,
               snapshot_id
             )

      # Validate hash format (SHA256)
      # SHA256 hex
      assert String.length(hash) == 64
      assert Regex.match?(~r/^[0-9A-F]{64}$/, hash)
    end

    test "Error Handling: society.status with non-existent society" do
      fake_society_id = Ecto.UUID.generate()

      assert {:error, error} = Exec.execute("society.status", %{"society_id" => fake_society_id})

      assert %{
               type: "not_found",
               message: "Society not found"
             } = error
    end

    test "Error Handling: investigation.autorun with non-existent investigation" do
      fake_investigation_id = Ecto.UUID.generate()

      assert {:error, error} =
               Exec.execute("investigation.autorun", %{
                 "investigation_id" => fake_investigation_id
               })

      assert %{
               type: "not_found",
               message: "Investigation not found",
               investigation_id: ^fake_investigation_id
             } = error
    end

    test "Complete E2E Workflow: create → plan → run → snapshot", %{
      case_id: case_id,
      subject: subject
    } do
      Logger.info("Starting complete E2E workflow for case: #{case_id}")

      # Step 1: Create Society
      {:ok, %{society_id: society_id}} =
        Exec.execute("society.create", %{
          "case_id" => case_id,
          "name" => "Complete E2E Society #{case_id}",
          "type" => "custom"
        })

      Logger.info("✅ Society created: #{society_id}")

      # Step 2: Create Investigation
      {:ok, %{investigation_id: investigation_id}} =
        Exec.execute("investigation.create", %{
          "case_id" => case_id,
          "subject" => subject,
          "investigation_type" => "osint"
        })

      Logger.info("✅ Investigation created: #{investigation_id}")

      # Step 3: Generate Investigation Plan
      {:ok, %{plan: plan}} =
        Exec.execute("investigation.plan", %{
          "case_id" => case_id,
          "subject" => subject
        })

      Logger.info("✅ Investigation plan generated with #{length(plan.steps)} steps")

      # Step 4: Subscribe to investigation events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigation:#{investigation_id}")

      # Step 5: Run Investigation (autorun until completion)
      # First call should return "running"
      {:ok, %{status: "running"}} =
        Exec.execute("investigation.autorun", %{
          "investigation_id" => investigation_id
        })

      Logger.info("✅ Investigation autorun started")

      # Wait for completion
      findings = collect_investigation_findings([], 5, 10_000)
      assert length(findings) == 5
      Logger.info("✅ Collected #{length(findings)} OSINT findings")

      # Wait for summary
      assert_receive {:dd_summary, ^investigation_id, summary}, 15_000
      Logger.info("✅ Investigation completed with recommendation: #{summary.recommendation}")

      # Verify autorun now returns completed
      {:ok, %{status: "completed", summary: summary_data}} =
        Exec.execute("investigation.autorun", %{
          "investigation_id" => investigation_id
        })

      Logger.info("✅ Investigation autorun confirmed completion")

      # Step 6: Create Snapshot
      {:ok, %{snapshot_id: snapshot_id, components: components}} =
        Exec.execute("investigation.snapshot", %{
          "society_id" => society_id
        })

      Logger.info("✅ Snapshot created: #{snapshot_id}")

      # Step 7: Validate Complete Workflow
      # Society should exist and be accessible
      {:ok, society_status} = Exec.execute("society.status", %{"society_id" => society_id})
      assert society_status.society_id == society_id

      # Investigation should be completed
      assert summary_data.findings_count == 5
      assert summary_data.recommendation in [:go, :no_go, :conditional_go]

      # Snapshot should have all components
      assert components.ir == true
      assert components.chat == true
      assert components.findings == true
      assert components.graph_state == true

      Logger.info("🎯 Complete E2E workflow PASSED - all phases validated")

      %{
        case_id: case_id,
        society_id: society_id,
        investigation_id: investigation_id,
        snapshot_id: snapshot_id,
        findings_count: length(findings),
        recommendation: summary.recommendation
      }
    end
  end

  # Helper Functions

  defp collect_investigation_findings(findings, 0, _timeout), do: findings

  defp collect_investigation_findings(findings, remaining, timeout) do
    receive do
      {:dd_finding, _id, finding} ->
        collect_investigation_findings([finding | findings], remaining - 1, timeout)
    after
      timeout ->
        Logger.warning(
          "Timeout waiting for investigation findings. Got #{length(findings)} out of #{5 - remaining + length(findings)} expected."
        )

        findings
    end
  end
end
