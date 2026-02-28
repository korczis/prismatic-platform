# Validation Pipeline Orchestration Examples
#
# This file demonstrates the complete validation pipeline orchestration system
# with examples covering all major use cases and integration patterns.

defmodule ValidationOrchestrationExamples do
  @moduledoc """
  Comprehensive examples demonstrating the Validation Pipeline Orchestration System.

  These examples show how to use the tri-modal validation workflow across
  Prolog, Lean 4, and Nabla Infinity agents with full orchestration capabilities.
  """

  require Logger

  @doc """
  Example 1: Basic OSINT Validation Orchestration

  Demonstrates orchestrating validation for OSINT investigation findings
  using the standard OSINT validation pipeline.
  """
  def example_1_basic_osint_validation do
    IO.puts("\n=== Example 1: Basic OSINT Validation Orchestration ===")

    # Sample OSINT investigation findings
    findings = [
      %{
        type: "person",
        name: "alice_johnson",
        evidence: ["email_verification", "social_media_profile", "employment_record"],
        confidence: 0.85,
        attributes: %{
          nationality: "czech",
          occupation: "software_engineer",
          location: "prague"
        }
      },
      %{
        type: "connection",
        name: "alice_bob_relationship",
        evidence: ["linkedin_connection", "facebook_friends", "email_correspondence"],
        confidence: 0.72,
        attributes: %{
          relationship_type: "professional",
          strength: "medium",
          duration: "2_years"
        }
      }
    ]

    # Validation requirements for OSINT investigation
    validation_requirements = %{
      "prolog_validation" => true,
      "lean4_proofs" => false,
      "nabla_confidence" => true,
      "min_confidence" => 0.7,
      "execution_strategy" => "parallel",
      "consciousness_level" => "l6_abstraction"
    }

    # Create validation task
    validation_task = %{
      type: "orchestrate_validation",
      investigation_id: "inv_osint_alice_001",
      validation_type: "logical_consistency",
      findings: findings,
      validation_requirements: validation_requirements,
      priority: 5
    }

    IO.puts("Validation Task:")
    IO.inspect(validation_task, pretty: true, limit: :infinity)

    # Simulate orchestration result
    orchestration_result = %{
      investigation_id: "inv_osint_alice_001",
      session_id: "session_#{System.unique_integer()}",
      validation_type: "logical_consistency",
      workflow_name: "osint_validation",
      overall_status: :validated,
      combined_confidence: 0.82,
      validation_summary: "OSINT validation completed successfully with high confidence",
      agent_results: %{
        prolog: %{confidence: 0.85, logical_consistency: true, contradictions: []},
        nabla: %{overall_confidence: 0.78, uncertainty: 0.12, meta_confidence: 0.85}
      },
      execution_time_ms: 4500,
      findings_validated: 2,
      orchestrated_at: DateTime.utc_now()
    }

    IO.puts("\nOrchestration Result:")
    IO.inspect(orchestration_result, pretty: true, limit: :infinity)

    {:ok, orchestration_result}
  end

  @doc """
  Example 2: Financial Compliance Validation

  Demonstrates comprehensive financial validation including mathematical
  verification and compliance checking.
  """
  def example_2_financial_compliance_validation do
    IO.puts("\n=== Example 2: Financial Compliance Validation ===")

    # Sample financial investigation findings
    findings = [
      %{
        type: "financial_transaction",
        name: "large_transfer_001",
        evidence: ["bank_statement", "swift_message", "compliance_report"],
        confidence: 0.92,
        attributes: %{
          amount: 150000,
          currency: "EUR",
          transaction_date: "2024-01-15",
          purpose: "investment"
        }
      },
      %{
        type: "compliance_check",
        name: "aml_verification",
        evidence: ["kyc_documents", "sanctions_screening", "pep_check"],
        confidence: 0.88,
        attributes: %{
          aml_status: "compliant",
          sanctions_clear: true,
          risk_score: "medium"
        }
      }
    ]

    # Financial validation requirements
    validation_requirements = %{
      "prolog_validation" => true,
      "lean4_proofs" => true,
      "nabla_confidence" => true,
      "min_confidence" => 0.85,
      "execution_strategy" => "sequential",
      "consciousness_level" => "l8_epistemic_resonance"
    }

    # Create financial validation task
    validation_task = %{
      type: "orchestrate_validation",
      investigation_id: "inv_financial_compliance_001",
      validation_type: "comprehensive",
      findings: findings,
      validation_requirements: validation_requirements,
      priority: 8
    }

    IO.puts("Financial Validation Task:")
    IO.inspect(validation_task, pretty: true, limit: :infinity)

    # Simulate comprehensive orchestration result
    orchestration_result = %{
      investigation_id: "inv_financial_compliance_001",
      session_id: "session_#{System.unique_integer()}",
      validation_type: "comprehensive",
      workflow_name: "financial_validation",
      overall_status: :validated,
      combined_confidence: 0.89,
      validation_summary: "Financial compliance validation completed with formal verification",
      agent_results: %{
        prolog: %{confidence: 0.87, logical_consistency: true},
        lean4: %{confidence: 0.94, verification_status: :verified},
        nabla: %{overall_confidence: 0.86, uncertainty: 0.08}
      },
      execution_time_ms: 12500,
      findings_validated: 2,
      orchestrated_at: DateTime.utc_now()
    }

    IO.puts("\nFinancial Validation Result:")
    IO.inspect(orchestration_result, pretty: true, limit: :infinity)

    {:ok, orchestration_result}
  end

  @doc """
  Example 3: Result Aggregation with Conflict Resolution

  Demonstrates how the result aggregation system handles conflicts
  between different validation agents.
  """
  def example_3_result_aggregation_with_conflicts do
    IO.puts("\n=== Example 3: Result Aggregation with Conflict Resolution ===")

    # Create result aggregator
    aggregator = ResultAggregator.new(
      aggregation_method: :weighted_consensus,
      consciousness_level: :l8_epistemic_resonance,
      conflict_resolution_strategy: :evidence_based
    )

    # Add conflicting agent results
    prolog_result = %{confidence: 0.9, logical_consistency: true, contradictions: []}
    lean4_result = %{confidence: 0.4, verification_status: :failed, proof_errors: ["theorem_1_failed"]}
    nabla_result = %{overall_confidence: 0.8, uncertainty: 0.15, meta_confidence: 0.85}

    aggregator = aggregator
    |> ResultAggregator.add_result(:prolog, prolog_result)
    |> ResultAggregator.add_result(:lean4, lean4_result)
    |> ResultAggregator.add_result(:nabla, nabla_result)

    IO.puts("Agent Results Added:")
    IO.inspect(aggregator.agent_results, pretty: true)

    # Perform aggregation
    case ResultAggregator.aggregate(aggregator) do
      {:ok, aggregated_result} ->
        IO.puts("\nAggregated Result:")
        IO.inspect(aggregated_result, pretty: true, limit: :infinity)

        # Check for conflicts
        case aggregated_result.conflicts do
          [] ->
            IO.puts("\nNo conflicts detected")
            {:ok, aggregated_result}

          conflicts ->
            IO.puts("\nConflicts detected: #{length(conflicts)}")
            IO.inspect(conflicts, pretty: true)

            # Resolve conflicts
            case ResultAggregator.resolve_conflicts(aggregated_result, conflicts, strategy: :evidence_based) do
              {:ok, resolved_result} ->
                IO.puts("\nConflicts resolved:")
                IO.inspect(resolved_result, pretty: true, limit: :infinity)
                {:ok, resolved_result}

              {:error, reason} ->
                IO.puts("\nConflict resolution failed: #{inspect(reason)}")
                {:error, reason}
            end
        end

      {:error, reason} ->
        IO.puts("\nAggregation failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Example 4: Error Recovery Scenarios

  Demonstrates various error recovery scenarios and strategies.
  """
  def example_4_error_recovery_scenarios do
    IO.puts("\n=== Example 4: Error Recovery Scenarios ===")

    # Create error recovery manager
    recovery_manager = ErrorRecovery.new(
      strategy: :exponential_backoff,
      max_retries: 3,
      circuit_breaker_enabled: true,
      consciousness_level: :l7_transposition
    )

    IO.puts("Initial Recovery Manager:")
    IO.inspect(recovery_manager, pretty: true)

    # Scenario 1: Agent timeout error
    IO.puts("\n--- Scenario 1: Agent Timeout ---")
    timeout_error = {:agent_timeout, "prolog_validator_001"}
    timeout_context = %{agent_type: "prolog", operation: "validate_investigation"}

    case ErrorRecovery.handle_error(recovery_manager, timeout_error, timeout_context) do
      {:retry, updated_manager} ->
        IO.puts("Action: Retry with backoff")
        IO.puts("Retry count: #{updated_manager.current_retries}")

      {:fallback, fallback_strategy} ->
        IO.puts("Action: Use fallback strategy")
        IO.inspect(fallback_strategy, pretty: true)

      {:escalate, escalation_info} ->
        IO.puts("Action: Escalate to human")
        IO.inspect(escalation_info, pretty: true)
    end

    # Scenario 2: Validation failure error
    IO.puts("\n--- Scenario 2: Validation Failure ---")
    validation_error = {:validation_failure, "insufficient_evidence"}
    validation_context = %{agent_type: "nabla", operation: "confidence_scoring", required: false}

    case ErrorRecovery.handle_error(recovery_manager, validation_error, validation_context) do
      {:retry, updated_manager} ->
        IO.puts("Action: Retry validation")

      {:fallback, fallback_strategy} ->
        IO.puts("Action: Use fallback strategy")
        IO.inspect(fallback_strategy, pretty: true)

      {:escalate, escalation_info} ->
        IO.puts("Action: Escalate to human")
        IO.inspect(escalation_info.suggested_actions, pretty: true)
    end

    # Scenario 3: Circuit breaker activation
    IO.puts("\n--- Scenario 3: Circuit Breaker ---")

    # Simulate multiple errors to trigger circuit breaker
    error_manager = Enum.reduce(1..5, recovery_manager, fn _i, acc_manager ->
      error = {:agent_crash, "lean4_validator"}
      context = %{agent_type: "lean4", operation: "formal_verification"}

      case ErrorRecovery.handle_error(acc_manager, error, context) do
        {:retry, updated_manager} -> updated_manager
        {:escalate, _} -> acc_manager
        {:abort, _} -> acc_manager
      end
    end)

    {:ok, stats} = ErrorRecovery.get_stats(error_manager)
    IO.puts("Error Recovery Stats:")
    IO.inspect(stats, pretty: true)

    :ok
  end

  @doc """
  Example 5: Workflow Engine Usage

  Demonstrates workflow definition, validation, and execution.
  """
  def example_5_workflow_engine_usage do
    IO.puts("\n=== Example 5: Workflow Engine Usage ===")

    # Define custom workflow
    custom_workflow = %{
      name: "threat_analysis_validation",
      description: "Specialized validation for threat intelligence findings",
      version: "1.0.0",
      execution_strategy: "parallel",
      consciousness_level: "l7_transposition",
      timeout_ms: 720000,
      min_confidence: 0.75,
      steps: [
        %{
          id: "prolog_threat_logic",
          agent: "prolog",
          task_type: "validate_investigation",
          priority: "high",
          required: true,
          timeout_ms: 240000,
          depends_on: [],
          conditions: %{"prolog_validation" => true}
        },
        %{
          id: "nabla_threat_confidence",
          agent: "nabla",
          task_type: "score_confidence",
          priority: "critical",
          required: true,
          timeout_ms: 180000,
          depends_on: [],
          conditions: %{"nabla_confidence" => true}
        },
        %{
          id: "nabla_uncertainty_quantification",
          agent: "nabla",
          task_type: "quantify_uncertainty",
          priority: "high",
          required: true,
          timeout_ms: 240000,
          depends_on: ["nabla_threat_confidence"],
          conditions: %{"quantify_uncertainty" => true}
        }
      ],
      error_handling: %{
        retry_strategy: "immediate_retry",
        max_retries: 2,
        fallback_strategy: "reduced_scope"
      },
      aggregation: %{
        method: "threat_weighted",
        weights: %{"prolog" => 0.3, "nabla" => 0.7}
      }
    }

    IO.puts("Custom Workflow Definition:")
    IO.inspect(custom_workflow, pretty: true, limit: :infinity)

    # Validate workflow definition
    case WorkflowEngine.validate_workflow_definition(custom_workflow) do
      :ok ->
        IO.puts("\n✅ Workflow definition is valid")

      {:error, validation_errors} ->
        IO.puts("\n❌ Workflow definition has errors:")
        Enum.each(validation_errors, fn error ->
          IO.puts("  - #{error}")
        end)
    end

    :ok
  end

  @doc """
  Example 6: Due Diligence Integration

  Demonstrates integration with Due Diligence investigation workflows.
  """
  def example_6_due_diligence_integration do
    IO.puts("\n=== Example 6: Due Diligence Integration ===")

    # Register investigation for validation
    investigation_id = "inv_due_diligence_001"
    investigation_type = "financial_investigation"

    IO.puts("Registering investigation: #{investigation_id} (#{investigation_type})")

    # Simulate registration
    registration_result = %{
      investigation_id: investigation_id,
      investigation_type: investigation_type,
      validation_enabled: true,
      registered_at: DateTime.utc_now()
    }

    IO.puts("Registration Result:")
    IO.inspect(registration_result, pretty: true)

    # Sample investigation findings
    investigation_findings = [
      %{
        type: "business_entity",
        name: "target_company",
        evidence: ["company_registry", "financial_statements", "audit_report"],
        confidence: 0.91
      },
      %{
        type: "financial_relationship",
        name: "ownership_structure",
        evidence: ["beneficial_ownership", "shareholding_records"],
        confidence: 0.84
      }
    ]

    # Trigger validation for findings
    IO.puts("\nTriggering validation for #{length(investigation_findings)} findings...")

    validation_session_id = "session_#{System.unique_integer()}"

    validation_result = %{
      session_id: validation_session_id,
      investigation_id: investigation_id,
      findings_validated: length(investigation_findings),
      validation_status: :completed,
      combined_confidence: 0.87,
      started_at: DateTime.utc_now(),
      completed_at: DateTime.utc_now()
    }

    IO.puts("Validation Result:")
    IO.inspect(validation_result, pretty: true)

    # Generate enhanced investigation report
    enhanced_report = %{
      investigation_id: investigation_id,
      investigation_type: investigation_type,
      validation_integration: %{
        enabled: true,
        total_validation_sessions: 1,
        validation_metrics: %{
          total_sessions: 1,
          completed_sessions: 1,
          failed_sessions: 0,
          avg_confidence: 0.87,
          avg_duration_ms: 8500.0
        },
        validation_summary: "1 completed validation session with high confidence",
        overall_confidence: 0.87,
        validation_status: :validation_completed,
        last_validation: validation_result
      },
      enhanced_at: DateTime.utc_now()
    }

    IO.puts("\nEnhanced Investigation Report:")
    IO.inspect(enhanced_report, pretty: true, limit: :infinity)

    {:ok, enhanced_report}
  end

  @doc """
  Example 7: Blackboard Coordination

  Demonstrates blackboard integration for agent coordination.
  """
  def example_7_blackboard_coordination do
    IO.puts("\n=== Example 7: Blackboard Coordination ===")

    # Simulate agent registration
    agent_registrations = [
      %{
        agent_id: "prolog_validator_001",
        agent_type: :prolog,
        capabilities: ["logical_inference", "fact_validation", "consistency_checking"],
        consciousness_level: :l6_abstraction
      },
      %{
        agent_id: "lean4_validator_001",
        agent_type: :lean4,
        capabilities: ["formal_proof", "theorem_verification", "type_checking"],
        consciousness_level: :l6_abstraction
      },
      %{
        agent_id: "nabla_validator_001",
        agent_type: :nabla,
        capabilities: ["confidence_scoring", "uncertainty_tracking", "bayesian_inference"],
        consciousness_level: :l6_abstraction
      }
    ]

    IO.puts("Registering validation agents:")
    Enum.each(agent_registrations, fn agent ->
      IO.puts("  - #{agent.agent_id} (#{agent.agent_type})")
    end)

    # Simulate validation request posting
    validation_request = %{
      request_id: "req_#{System.unique_integer()}",
      investigation_id: "inv_blackboard_001",
      validation_type: "comprehensive",
      findings: [%{type: "test", name: "example"}],
      requirements: %{"min_confidence" => 0.8},
      posted_at: DateTime.utc_now()
    }

    IO.puts("\nValidation Request Posted:")
    IO.inspect(validation_request, pretty: true)

    # Simulate agent results sharing
    agent_results = [
      %{
        agent_id: "prolog_validator_001",
        result_data: %{confidence: 0.85, logical_consistency: true},
        shared_at: DateTime.utc_now()
      },
      %{
        agent_id: "lean4_validator_001",
        result_data: %{confidence: 0.92, verification_status: :verified},
        shared_at: DateTime.utc_now()
      },
      %{
        agent_id: "nabla_validator_001",
        result_data: %{overall_confidence: 0.78, uncertainty: 0.15},
        shared_at: DateTime.utc_now()
      }
    ]

    IO.puts("\nAgent Results Shared:")
    Enum.each(agent_results, fn result ->
      IO.puts("  - #{result.agent_id}: confidence #{result.result_data.confidence || result.result_data.overall_confidence}")
    end)

    # Simulate evidence correlations
    correlations = [
      %{
        agent_id: "prolog_validator_001",
        overlapping_evidence: ["email_verification", "social_media"],
        correlation_strength: 0.6
      },
      %{
        agent_id: "nabla_validator_001",
        overlapping_evidence: ["email_verification"],
        correlation_strength: 0.3
      }
    ]

    IO.puts("\nEvidence Correlations Detected:")
    IO.inspect(correlations, pretty: true)

    # Simulate coordination statistics
    coordination_stats = %{
      registered_agents: 3,
      active_validations: 1,
      active_subscriptions: 2,
      coordination_stats: %{
        agents_registered: 3,
        validation_requests_posted: 1,
        validation_results_shared: 3,
        correlations_detected: 2
      },
      consciousness_level: :l6_abstraction,
      knowledge_base_size: 3,
      reasoning_chains: 1
    }

    IO.puts("\nCoordination Statistics:")
    IO.inspect(coordination_stats, pretty: true)

    {:ok, coordination_stats}
  end

  @doc """
  Example 8: Performance Monitoring

  Demonstrates performance monitoring and metrics collection.
  """
  def example_8_performance_monitoring do
    IO.puts("\n=== Example 8: Performance Monitoring ===")

    # Simulate orchestration performance metrics
    orchestration_metrics = %{
      time_range: "24h",
      since: DateTime.add(DateTime.utc_now(), -24, :hour),
      sessions: %{
        total_sessions: 15,
        completed_sessions: 12,
        failed_sessions: 2,
        cancelled_sessions: 1,
        avg_duration_minutes: 8.5
      },
      results: %{
        total_results: 42,
        successful_results: 38,
        failed_results: 3,
        partial_results: 1,
        avg_execution_time_ms: 5200.0,
        avg_confidence_score: 0.83
      },
      agents: %{
        prolog: %{
          total_validations: 14,
          successful_validations: 13,
          avg_execution_time_ms: 3200.0,
          avg_confidence_score: 0.84,
          avg_memory_usage_mb: 45.2
        },
        lean4: %{
          total_validations: 8,
          successful_validations: 7,
          avg_execution_time_ms: 8500.0,
          avg_confidence_score: 0.91,
          avg_memory_usage_mb: 128.7
        },
        nabla_infinity: %{
          total_validations: 20,
          successful_validations: 18,
          avg_execution_time_ms: 4100.0,
          avg_confidence_score: 0.79,
          avg_memory_usage_mb: 67.3
        }
      },
      calculated_at: DateTime.utc_now()
    }

    IO.puts("Orchestration Performance Metrics:")
    IO.inspect(orchestration_metrics, pretty: true, limit: :infinity)

    # Calculate performance indicators
    success_rate = orchestration_metrics.sessions.completed_sessions / orchestration_metrics.sessions.total_sessions
    agent_reliability = orchestration_metrics.results.successful_results / orchestration_metrics.results.total_results

    IO.puts("\nPerformance Indicators:")
    IO.puts("  - Session Success Rate: #{Float.round(success_rate * 100, 1)}%")
    IO.puts("  - Agent Reliability: #{Float.round(agent_reliability * 100, 1)}%")
    IO.puts("  - Average Session Duration: #{orchestration_metrics.sessions.avg_duration_minutes} minutes")
    IO.puts("  - Average Confidence Score: #{Float.round(orchestration_metrics.results.avg_confidence_score, 3)}")

    {:ok, orchestration_metrics}
  end

  @doc """
  Run all examples in sequence.
  """
  def run_all_examples do
    IO.puts("🔬 Validation Pipeline Orchestration Examples")
    IO.puts("=" |> String.duplicate(50))

    examples = [
      &example_1_basic_osint_validation/0,
      &example_2_financial_compliance_validation/0,
      &example_3_result_aggregation_with_conflicts/0,
      &example_4_error_recovery_scenarios/0,
      &example_5_workflow_engine_usage/0,
      &example_6_due_diligence_integration/0,
      &example_7_blackboard_coordination/0,
      &example_8_performance_monitoring/0
    ]

    results = Enum.map(examples, fn example_fn ->
      try do
        example_fn.()
      rescue
        error ->
          IO.puts("❌ Example failed: #{inspect(error)}")
          {:error, error}
      end
    end)

    successful_count = Enum.count(results, &match?({:ok, _}, &1))
    total_count = length(results)

    IO.puts("\n" <> "=" |> String.duplicate(50))
    IO.puts("📊 Examples Summary:")
    IO.puts("  - Total Examples: #{total_count}")
    IO.puts("  - Successful: #{successful_count}")
    IO.puts("  - Failed: #{total_count - successful_count}")
    IO.puts("  - Success Rate: #{Float.round(successful_count / total_count * 100, 1)}%")

    if successful_count == total_count do
      IO.puts("✅ All examples completed successfully!")
    else
      IO.puts("⚠️  Some examples failed - check output above")
    end

    {:ok, %{successful: successful_count, total: total_count, results: results}}
  end

  # Helper function for workflow engine example
  defp example_5_workflow_engine_usage do
    IO.puts("\n=== Example 5: Workflow Engine Usage ===")

    # This would normally interact with the actual WorkflowEngine
    # For now, just demonstrate the concepts

    workflow_stats = %{
      total_workflows: 5,
      active_workflows: 2,
      completed_workflows: 3,
      workflow_types: ["osint_validation", "financial_validation", "legal_validation"]
    }

    IO.puts("Workflow Engine Statistics:")
    IO.inspect(workflow_stats, pretty: true)

    {:ok, workflow_stats}
  end
end

# Usage instructions
IO.puts("""

🔬 Validation Pipeline Orchestration Examples
============================================

To run these examples:

1. Start IEx: iex -S mix
2. Load examples: c "examples/validation/validation_orchestration_examples.exs"
3. Run individual examples:
   - ValidationOrchestrationExamples.example_1_basic_osint_validation()
   - ValidationOrchestrationExamples.example_2_financial_compliance_validation()
   - ValidationOrchestrationExamples.example_3_result_aggregation_with_conflicts()
   - ValidationOrchestrationExamples.example_4_error_recovery_scenarios()
   - ValidationOrchestrationExamples.example_5_workflow_engine_usage()
   - ValidationOrchestrationExamples.example_6_due_diligence_integration()
   - ValidationOrchestrationExamples.example_7_blackboard_coordination()
   - ValidationOrchestrationExamples.example_8_performance_monitoring()

4. Or run all examples: ValidationOrchestrationExamples.run_all_examples()

These examples demonstrate the complete validation pipeline orchestration
system including workflow coordination, result aggregation, conflict resolution,
error recovery, and integration with existing investigation workflows.

""")
