defmodule Prismatic.LLM.IR.V2Test do
  use ExUnit.Case, async: true
  # doctest  Prismatic.LLM.IR.V2
  # (broken: %{...} placeholder in @doc)

  alias Prismatic.LLM.IR.V2

  describe "new/1" do
    test "creates valid IR v0.2 with minimal required fields" do
      attrs = %{
        society_id: "soc-123",
        case_id: "case-456",
        title: "Test Investigation"
      }

      assert {:ok, ir} = V2.new(attrs)
      assert ir.version == "0.2"
      assert ir.society_id == "soc-123"
      assert ir.case_id == "case-456"
      assert ir.title == "Test Investigation"
      assert ir.steps == []
      assert ir.progress.status == :queued
      assert ir.progress.completion_percentage == 0.0
      assert %DateTime{} = ir.created_at
      assert %DateTime{} = ir.updated_at
    end

    test "creates IR with complete configuration" do
      attrs = %{
        society_id: "soc-123",
        case_id: "case-456",
        title: "M&A Due Diligence",
        description: "Complete company analysis",
        steps: [
          %{
            id: "coordination",
            agent: "mendel",
            action: "coordinate",
            parameters: %{},
            timeout_seconds: 30,
            retry_count: 0,
            dependencies: []
          },
          %{
            id: "ares_lookup",
            agent: "ares",
            action: "company_profile",
            parameters: %{ico: "24138819"},
            timeout_seconds: 60,
            retry_count: 3,
            dependencies: ["coordination"]
          },
          %{
            id: "justice_verify",
            agent: "justice_cz",
            action: "legal_verify",
            parameters: %{ico: "24138819"},
            timeout_seconds: 90,
            retry_count: 2,
            dependencies: ["ares_lookup"]
          },
          %{
            id: "legal_review",
            agent: "legal_analyst",
            action: "review",
            parameters: %{},
            timeout_seconds: 120,
            retry_count: 1,
            dependencies: ["justice_verify"]
          },
          %{
            id: "financial_analysis",
            agent: "finance_analyst",
            action: "analyze",
            parameters: %{},
            timeout_seconds: 120,
            retry_count: 1,
            dependencies: ["ares_lookup"]
          }
        ],
        connections: [
          %{from: "coordination", to: "ares_lookup", condition: nil},
          %{from: "ares_lookup", to: "justice_verify", condition: nil},
          %{from: "ares_lookup", to: "financial_analysis", condition: nil}
        ],
        roles: %{
          coordinator: "mendel",
          analysts: ["ares", "justice_cz"],
          specialists: %{legal: "legal_analyst", financial: "finance_analyst"}
        },
        policy: %{
          gdpr_consent: true,
          data_retention_days: 90,
          geographic_restrictions: ["CZ", "EU"],
          ethical_guidelines: ["respect_privacy", "verify_consent"],
          data_classification: "confidential"
        },
        metadata: %{
          created_by: "user@example.com",
          investigation_type: "due_diligence"
        }
      }

      assert {:ok, ir} = V2.new(attrs)
      assert length(ir.steps) == 5
      assert length(ir.connections) == 3
      assert ir.roles.coordinator == "mendel"
      assert length(ir.roles.analysts) == 2
      assert map_size(ir.roles.specialists) == 2
      assert ir.policy.gdpr_consent == true
      assert ir.policy.data_retention_days == 90
    end

    test "returns error when required fields missing" do
      # Missing title raises KeyError
      assert_raise KeyError, fn ->
        V2.new(%{society_id: "123", case_id: "456"})
      end

      # Missing case_id raises KeyError
      assert_raise KeyError, fn ->
        V2.new(%{society_id: "123", title: "Test"})
      end

      # Missing society_id raises KeyError
      assert_raise KeyError, fn ->
        V2.new(%{case_id: "456", title: "Test"})
      end
    end

    test "returns error when society_id is empty" do
      attrs = %{society_id: "", case_id: "456", title: "Test"}
      assert {:error, :society_id_required} = V2.new(attrs)
    end

    test "returns error when case_id is empty" do
      attrs = %{society_id: "123", case_id: "", title: "Test"}
      assert {:error, :case_id_required} = V2.new(attrs)
    end

    test "returns error when title is empty" do
      attrs = %{society_id: "123", case_id: "456", title: ""}
      assert {:error, :title_required} = V2.new(attrs)
    end
  end

  describe "validate/1" do
    test "validates correct IR structure" do
      {:ok, ir} =
        V2.new(%{
          society_id: "soc-123",
          case_id: "case-456",
          title: "Test",
          steps: [
            %{id: "step1", agent: "agent1", action: "lookup", parameters: %{}}
          ]
        })

      assert :ok = V2.validate(ir)
    end

    test "detects duplicate step IDs" do
      attrs = %{
        society_id: "soc-123",
        case_id: "case-456",
        title: "Test",
        steps: [
          %{id: "step1", agent: "agent1", action: "lookup", parameters: %{}},
          %{id: "step1", agent: "agent2", action: "analyze", parameters: %{}}
        ]
      }

      assert {:error, {:duplicate_step_ids, ["step1"]}} = V2.new(attrs)
    end

    test "detects invalid connections" do
      attrs = %{
        society_id: "soc-123",
        case_id: "case-456",
        title: "Test",
        steps: [
          %{id: "step1", agent: "agent1", action: "lookup", parameters: %{}}
        ],
        connections: [
          %{from: "step1", to: "nonexistent_step"}
        ]
      }

      assert {:error, {:invalid_connections, _}} = V2.new(attrs)
    end

    test "detects invalid coordinator role" do
      attrs = %{
        society_id: "soc-123",
        case_id: "case-456",
        title: "Test",
        steps: [
          %{id: "step1", agent: "agent1", action: "lookup", parameters: %{}}
        ],
        roles: %{
          coordinator: "nonexistent_agent",
          analysts: [],
          specialists: %{}
        }
      }

      assert {:error, {:invalid_coordinator, "nonexistent_agent"}} = V2.new(attrs)
    end

    test "detects invalid analyst roles" do
      attrs = %{
        society_id: "soc-123",
        case_id: "case-456",
        title: "Test",
        steps: [
          %{id: "step1", agent: "agent1", action: "lookup", parameters: %{}}
        ],
        roles: %{
          coordinator: "agent1",
          analysts: ["nonexistent_agent"],
          specialists: %{}
        }
      }

      assert {:error, :invalid_analysts} = V2.new(attrs)
    end

    test "detects invalid specialist roles" do
      attrs = %{
        society_id: "soc-123",
        case_id: "case-456",
        title: "Test",
        steps: [
          %{id: "step1", agent: "agent1", action: "lookup", parameters: %{}}
        ],
        roles: %{
          coordinator: "agent1",
          analysts: [],
          specialists: %{legal: "nonexistent_agent"}
        }
      }

      assert {:error, :invalid_specialists} = V2.new(attrs)
    end

    test "detects invalid GDPR consent type" do
      attrs = %{
        society_id: "soc-123",
        case_id: "case-456",
        title: "Test",
        policy: %{gdpr_consent: "yes"}
      }

      assert {:error, :gdpr_consent_must_be_boolean} = V2.new(attrs)
    end

    test "detects invalid data retention days" do
      attrs = %{
        society_id: "soc-123",
        case_id: "case-456",
        title: "Test",
        policy: %{gdpr_consent: true, data_retention_days: 0}
      }

      assert {:error, :invalid_data_retention_days} = V2.new(attrs)
    end
  end

  describe "update_progress/3" do
    setup do
      {:ok, ir} =
        V2.new(%{
          society_id: "soc-123",
          case_id: "case-456",
          title: "Test",
          steps: [
            %{id: "step1", agent: "agent1", action: "lookup", parameters: %{}},
            %{id: "step2", agent: "agent2", action: "analyze", parameters: %{}}
          ]
        })

      %{ir: ir}
    end

    test "updates status to running", %{ir: ir} do
      assert {:ok, updated_ir} = V2.update_progress(ir, :running)
      assert updated_ir.progress.status == :running
      assert %DateTime{} = updated_ir.progress.updated_at
    end

    test "tracks current step", %{ir: ir} do
      assert {:ok, updated_ir} = V2.update_progress(ir, :running, current_step: "step1")
      assert updated_ir.progress.status == :running
      assert updated_ir.progress.current_step == "step1"
    end

    test "tracks completed steps", %{ir: ir} do
      {:ok, ir1} = V2.update_progress(ir, :running, current_step: "step1")

      {:ok, ir2} =
        V2.update_progress(ir1, :running, completed_step: "step1", current_step: "step2")

      assert "step1" in ir2.progress.completed_steps
      assert ir2.progress.current_step == "step2"
      assert ir2.progress.completion_percentage == 50.0
    end

    test "tracks failed steps", %{ir: ir} do
      {:ok, updated_ir} = V2.update_progress(ir, :running, failed_step: "step1")

      assert "step1" in updated_ir.progress.failed_steps
    end

    test "calculates completion percentage", %{ir: ir} do
      {:ok, ir1} = V2.update_progress(ir, :running, completed_step: "step1")
      assert ir1.progress.completion_percentage == 50.0

      {:ok, ir2} = V2.update_progress(ir1, :completed, completed_step: "step2")
      assert ir2.progress.completion_percentage == 100.0
    end

    test "handles multiple completed steps without duplicates", %{ir: ir} do
      {:ok, ir1} = V2.update_progress(ir, :running, completed_step: "step1")
      {:ok, ir2} = V2.update_progress(ir1, :running, completed_step: "step1")

      assert length(ir2.progress.completed_steps) == 1
    end
  end

  describe "assign_role/4" do
    setup do
      {:ok, ir} =
        V2.new(%{
          society_id: "soc-123",
          case_id: "case-456",
          title: "Test",
          steps: [
            %{id: "step1", agent: "agent1", action: "lookup", parameters: %{}},
            %{id: "step2", agent: "agent2", action: "analyze", parameters: %{}}
          ]
        })

      %{ir: ir}
    end

    test "assigns coordinator role", %{ir: ir} do
      assert {:ok, updated_ir} = V2.assign_role(ir, :coordinator, "agent1")
      assert updated_ir.roles.coordinator == "agent1"
    end

    test "assigns analyst role", %{ir: ir} do
      assert {:ok, updated_ir} = V2.assign_role(ir, :analyst, "agent1")
      assert "agent1" in updated_ir.roles.analysts

      assert {:ok, updated_ir2} = V2.assign_role(updated_ir, :analyst, "agent2")
      assert length(updated_ir2.roles.analysts) == 2
    end

    test "assigns specialist role with domain", %{ir: ir} do
      assert {:ok, updated_ir} = V2.assign_role(ir, :specialist, "agent1", domain: "legal")
      assert updated_ir.roles.specialists.legal == "agent1"
    end

    test "returns error when specialist domain missing", %{ir: ir} do
      assert {:error, :domain_required_for_specialist} = V2.assign_role(ir, :specialist, "agent1")
    end

    test "returns error for invalid role type", %{ir: ir} do
      assert {:error, {:invalid_role_type, :invalid}} =
               V2.assign_role(ir, :invalid, "agent1")
    end

    test "prevents duplicate analysts", %{ir: ir} do
      {:ok, ir1} = V2.assign_role(ir, :analyst, "agent1")
      {:ok, ir2} = V2.assign_role(ir1, :analyst, "agent1")

      assert length(ir2.roles.analysts) == 1
    end
  end

  describe "to_json/1 and from_json/1" do
    test "round-trip conversion preserves data" do
      {:ok, original_ir} =
        V2.new(%{
          society_id: "soc-123",
          case_id: "case-456",
          title: "M&A Due Diligence",
          description: "Complete analysis",
          steps: [
            %{
              id: "step1",
              agent: "agent1",
              action: "lookup",
              parameters: %{"param1" => "value1"},
              timeout_seconds: 60,
              retry_count: 2,
              dependencies: []
            },
            %{
              id: "step2",
              agent: "agent2",
              action: "analyze",
              parameters: %{},
              timeout_seconds: 120,
              retry_count: 1,
              dependencies: ["step1"]
            }
          ],
          connections: [
            %{from: "step1", to: "step2", condition: "success"}
          ],
          roles: %{
            coordinator: "agent1",
            analysts: ["agent1", "agent2"],
            specialists: %{}
          },
          policy: %{
            gdpr_consent: true,
            data_retention_days: 90,
            geographic_restrictions: ["CZ"],
            ethical_guidelines: ["respect_privacy"],
            data_classification: "confidential"
          }
        })

      json = V2.to_json(original_ir)
      assert json["version"] == "0.2"
      assert json["society_id"] == "soc-123"
      assert json["title"] == "M&A Due Diligence"

      assert {:ok, restored_ir} = V2.from_json(json)
      assert restored_ir.version == original_ir.version
      assert restored_ir.society_id == original_ir.society_id
      assert restored_ir.title == original_ir.title
      assert length(restored_ir.steps) == length(original_ir.steps)
      assert restored_ir.policy.gdpr_consent == original_ir.policy.gdpr_consent
    end

    test "to_json includes all required fields" do
      {:ok, ir} =
        V2.new(%{
          society_id: "soc-123",
          case_id: "case-456",
          title: "Test"
        })

      json = V2.to_json(ir)

      assert Map.has_key?(json, "version")
      assert Map.has_key?(json, "society_id")
      assert Map.has_key?(json, "case_id")
      assert Map.has_key?(json, "title")
      assert Map.has_key?(json, "steps")
      assert Map.has_key?(json, "connections")
      assert Map.has_key?(json, "roles")
      assert Map.has_key?(json, "progress")
      assert Map.has_key?(json, "policy")
      assert Map.has_key?(json, "created_at")
      assert Map.has_key?(json, "updated_at")
    end

    test "from_json validates data" do
      invalid_json = %{
        "version" => "0.2",
        "society_id" => "",
        "case_id" => "456",
        "title" => "Test"
      }

      assert {:error, :society_id_required} = V2.from_json(invalid_json)
    end

    test "from_json handles malformed JSON gracefully" do
      malformed_json = %{
        "version" => "0.2",
        "steps" => "not_an_array"
      }

      assert {:error, {:json_parse_error, _}} = V2.from_json(malformed_json)
    end
  end

  describe "progress tracking integration" do
    test "complete investigation workflow" do
      {:ok, ir} =
        V2.new(%{
          society_id: "soc-123",
          case_id: "case-456",
          title: "Test Investigation",
          steps: [
            %{id: "step1", agent: "agent1", action: "lookup", parameters: %{}},
            %{id: "step2", agent: "agent2", action: "analyze", parameters: %{}},
            %{id: "step3", agent: "agent3", action: "report", parameters: %{}}
          ]
        })

      # Start investigation
      {:ok, ir} = V2.update_progress(ir, :running, current_step: "step1")
      assert ir.progress.status == :running
      assert ir.progress.completion_percentage == 0.0

      # Complete step 1
      {:ok, ir} = V2.update_progress(ir, :running, completed_step: "step1", current_step: "step2")
      assert ir.progress.completion_percentage == Float.round(100.0 / 3, 2)

      # Complete step 2
      {:ok, ir} = V2.update_progress(ir, :running, completed_step: "step2", current_step: "step3")
      assert ir.progress.completion_percentage == Float.round(200.0 / 3, 2)

      # Complete step 3
      {:ok, ir} = V2.update_progress(ir, :completed, completed_step: "step3")
      assert ir.progress.status == :completed
      assert ir.progress.completion_percentage == 100.0
      assert length(ir.progress.completed_steps) == 3
    end

    test "handles failure scenarios" do
      {:ok, ir} =
        V2.new(%{
          society_id: "soc-123",
          case_id: "case-456",
          title: "Test",
          steps: [
            %{id: "step1", agent: "agent1", action: "lookup", parameters: %{}},
            %{id: "step2", agent: "agent2", action: "analyze", parameters: %{}}
          ]
        })

      {:ok, ir} = V2.update_progress(ir, :running, current_step: "step1")
      {:ok, ir} = V2.update_progress(ir, :running, failed_step: "step1", current_step: "step2")

      assert "step1" in ir.progress.failed_steps
      assert ir.progress.current_step == "step2"
      # Completion percentage only counts completed steps
      assert ir.progress.completion_percentage == 0.0
    end
  end

  describe "role assignment workflow" do
    test "complete role assignment" do
      {:ok, ir} =
        V2.new(%{
          society_id: "soc-123",
          case_id: "case-456",
          title: "Test",
          steps: [
            %{id: "step1", agent: "mendel", action: "coordinate", parameters: %{}},
            %{id: "step2", agent: "ares", action: "lookup", parameters: %{}},
            %{id: "step3", agent: "justice", action: "verify", parameters: %{}},
            %{id: "step4", agent: "legal", action: "review", parameters: %{}}
          ]
        })

      {:ok, ir} = V2.assign_role(ir, :coordinator, "mendel")
      {:ok, ir} = V2.assign_role(ir, :analyst, "ares")
      {:ok, ir} = V2.assign_role(ir, :analyst, "justice")
      {:ok, ir} = V2.assign_role(ir, :specialist, "legal", domain: "legal_review")

      assert ir.roles.coordinator == "mendel"
      assert length(ir.roles.analysts) == 2
      assert ir.roles.specialists.legal_review == "legal"
    end
  end

  describe "policy enforcement" do
    test "GDPR consent tracking" do
      {:ok, ir_no_consent} =
        V2.new(%{
          society_id: "soc-123",
          case_id: "case-456",
          title: "Test"
        })

      assert ir_no_consent.policy.gdpr_consent == false

      {:ok, ir_with_consent} =
        V2.new(%{
          society_id: "soc-123",
          case_id: "case-456",
          title: "Test",
          policy: %{gdpr_consent: true}
        })

      assert ir_with_consent.policy.gdpr_consent == true
    end

    test "data retention policy" do
      {:ok, ir} =
        V2.new(%{
          society_id: "soc-123",
          case_id: "case-456",
          title: "Test",
          policy: %{gdpr_consent: true, data_retention_days: 180}
        })

      assert ir.policy.data_retention_days == 180
    end

    test "geographic restrictions" do
      {:ok, ir} =
        V2.new(%{
          society_id: "soc-123",
          case_id: "case-456",
          title: "Test",
          policy: %{
            gdpr_consent: true,
            data_retention_days: 90,
            geographic_restrictions: ["CZ", "SK", "EU"]
          }
        })

      assert length(ir.policy.geographic_restrictions) == 3
      assert "CZ" in ir.policy.geographic_restrictions
    end
  end
end
