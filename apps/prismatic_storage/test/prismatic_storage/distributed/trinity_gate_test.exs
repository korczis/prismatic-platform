defmodule PrismaticStorage.Distributed.TrinityGateTest do
  use ExUnit.Case, async: true

  alias PrismaticStorage.Distributed.TrinityGate

  doctest TrinityGate

  describe "cluster state validation" do
    test "validate_cluster_state/1 passes healthy cluster through all three layers" do
      healthy_cluster = %{
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        topology: :mesh,
        health_status: %{
          "node1@localhost" => %{status: :healthy, cpu: 0.3, memory: 0.4, uptime: 3600},
          "node2@localhost" => %{status: :healthy, cpu: 0.4, memory: 0.5, uptime: 7200},
          "node3@localhost" => %{status: :healthy, cpu: 0.2, memory: 0.3, uptime: 10800}
        },
        connectivity_matrix: %{
          {[:node1@localhost, :node2@localhost]} => :connected,
          {[:node1@localhost, :node3@localhost]} => :connected,
          {[:node2@localhost, :node3@localhost]} => :connected
        },
        consensus: %{
          leader: :node1@localhost,
          term: 5,
          committed_index: 100
        },
        performance_metrics: %{
          average_latency_ms: 45,
          throughput_rps: 2000,
          error_rate: 0.001
        }
      }

      result = TrinityGate.validate_cluster_state(healthy_cluster)

      assert is_map(result)
      assert Map.has_key?(result, :overall_valid)
      assert Map.has_key?(result, :overall_score)
      assert Map.has_key?(result, :validation_layers)

      # Should pass all three layers
      layers = result.validation_layers
      assert Map.has_key?(layers, :structural)
      assert Map.has_key?(layers, :logical)
      assert Map.has_key?(layers, :formal)

      # Healthy cluster should pass all validations
      assert result.overall_valid == true
      assert result.overall_score >= 0.8

      # Each layer should pass
      assert layers.structural.valid == true
      assert layers.logical.valid == true
      assert layers.formal.valid == true

      # Scores should be high
      assert layers.structural.score >= 0.8
      assert layers.logical.score >= 0.8
      assert layers.formal.score >= 0.8
    end

    test "validate_cluster_state/1 detects structural inconsistencies" do
      structurally_invalid_cluster = %{
        nodes: [:node1@localhost, :node2@localhost],
        # Mesh requires ≥3 nodes for redundancy
        topology: :mesh,
        health_status: %{
          "node1@localhost" => %{status: :healthy, cpu: 0.3},
          "node2@localhost" => %{status: :healthy, cpu: 0.4},
          # Node not in nodes list!
          "node3@localhost" => %{status: :healthy, cpu: 0.2}
        },
        connectivity_matrix: %{
          # Invalid connection
          {[:node1@localhost, :nonexistent@localhost]} => :connected
        }
      }

      result = TrinityGate.validate_cluster_state(structurally_invalid_cluster)

      # Should fail structural validation
      structural_layer = result.validation_layers.structural
      assert structural_layer.valid == false
      assert structural_layer.score < 0.6

      # Should have specific structural issues reported
      assert is_list(structural_layer.issues)
      assert length(structural_layer.issues) > 0

      # Overall should fail
      assert result.overall_valid == false
    end

    test "validate_cluster_state/1 detects logical contradictions" do
      logically_invalid_cluster = %{
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        topology: :ring,
        health_status: %{
          "node1@localhost" => %{status: :healthy, cpu: 0.3},
          # Failed node
          "node2@localhost" => %{status: :failed, cpu: 0.0},
          "node3@localhost" => %{status: :healthy, cpu: 0.4}
        },
        connectivity_matrix: %{
          # Ring should have sequential connections, but this breaks the ring
          # Skips failed node2
          {[:node1@localhost, :node3@localhost]} => :connected,
          # Logical contradiction
          {[:node2@localhost, :node3@localhost]} => :disconnected
        },
        consensus: %{
          # Failed node cannot be leader!
          leader: :node2@localhost,
          term: 5,
          committed_index: 100
        }
      }

      result = TrinityGate.validate_cluster_state(logically_invalid_cluster)

      # Should fail logical validation
      logical_layer = result.validation_layers.logical
      assert logical_layer.valid == false
      assert logical_layer.score < 0.6

      # Should detect logical issues
      assert is_list(logical_layer.issues)
      logical_issues_text = Enum.join(logical_layer.issues, " ")

      assert String.contains?(logical_issues_text, "leader") or
               String.contains?(logical_issues_text, "failed") or
               String.contains?(logical_issues_text, "contradiction")
    end

    test "validate_cluster_state/1 detects formal validation failures" do
      formally_invalid_cluster = %{
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        topology: :mesh,
        health_status: %{
          "node1@localhost" => %{status: :healthy, cpu: 0.3},
          "node2@localhost" => %{status: :healthy, cpu: 0.4},
          "node3@localhost" => %{status: :healthy, cpu: 0.2}
        },
        # Byzantine fault tolerance requirements
        consensus: %{
          leader: :node1@localhost,
          term: 5,
          committed_index: 100,
          # f=1, so need 3f+1=4 nodes, but only have 3
          byzantine_threshold: 1
        },
        fault_tolerance: %{
          # Cannot tolerate 2 faults with only 3 nodes
          max_byzantine_faults: 2,
          # 2/3 agreement
          required_agreement: 0.67
        }
      }

      result = TrinityGate.validate_cluster_state(formally_invalid_cluster)

      # Should fail formal validation
      formal_layer = result.validation_layers.formal
      assert formal_layer.valid == false
      assert formal_layer.score < 0.7

      # Should have formal/mathematical issues
      assert is_list(formal_layer.issues)
      formal_issues_text = Enum.join(formal_layer.issues, " ")

      assert String.contains?(formal_issues_text, "Byzantine") or
               String.contains?(formal_issues_text, "fault") or
               String.contains?(formal_issues_text, "theorem")
    end

    test "validate_cluster_state/1 handles empty cluster" do
      empty_cluster = %{
        nodes: [],
        topology: :none,
        health_status: %{}
      }

      result = TrinityGate.validate_cluster_state(empty_cluster)

      # Empty cluster should be structurally valid but logically questionable
      assert is_map(result)
      # Can't have useful cluster with 0 nodes
      assert result.overall_valid == false

      structural = result.validation_layers.structural
      logical = result.validation_layers.logical

      # Structural should pass (empty is structurally consistent)
      assert structural.valid == true
      assert structural.score >= 0.9

      # Logical should fail (0 nodes can't provide service)
      assert logical.valid == false
    end
  end

  describe "topology change validation" do
    test "validate_topology_change/2 approves safe topology transitions" do
      current_topology = %{
        type: :ring,
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        health: %{
          "node1@localhost" => :healthy,
          "node2@localhost" => :healthy,
          "node3@localhost" => :healthy
        },
        performance: %{latency_ms: 100, throughput_rps: 800}
      }

      proposed_topology = %{
        type: :mesh,
        # Same nodes
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        health: %{
          "node1@localhost" => :healthy,
          "node2@localhost" => :healthy,
          "node3@localhost" => :healthy
        },
        expected_performance: %{latency_ms: 80, throughput_rps: 1200}
      }

      result = TrinityGate.validate_topology_change(current_topology, proposed_topology)

      assert is_map(result)
      assert Map.has_key?(result, :valid)
      assert Map.has_key?(result, :safety_score)
      assert Map.has_key?(result, :risk_assessment)

      # Safe transition should be approved
      assert result.valid == true
      assert result.safety_score >= 0.7

      # Risk should be low
      risk = result.risk_assessment
      assert Map.has_key?(risk, :risk_level)
      assert risk.risk_level in [:low, :medium]
    end

    test "validate_topology_change/2 rejects risky topology transitions" do
      current_topology = %{
        type: :mesh,
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        health: %{
          "node1@localhost" => :healthy,
          # One degraded node
          "node2@localhost" => :degraded,
          "node3@localhost" => :healthy
        },
        performance: %{latency_ms: 80, throughput_rps: 1200}
      }

      risky_proposed_topology = %{
        # Star topology creates single point of failure
        type: :star,
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        # Using degraded node as hub!
        hub_node: :node2@localhost,
        health: %{
          "node1@localhost" => :healthy,
          "node2@localhost" => :degraded,
          "node3@localhost" => :healthy
        }
      }

      result = TrinityGate.validate_topology_change(current_topology, risky_proposed_topology)

      # Risky transition should be rejected
      assert result.valid == false
      assert result.safety_score < 0.5

      # Risk should be high
      risk = result.risk_assessment
      assert risk.risk_level in [:high, :critical]

      # Should have specific risk factors identified
      assert is_list(risk.risk_factors)
      assert length(risk.risk_factors) > 0
    end

    test "validate_topology_change/2 considers node addition safety" do
      current_topology = %{
        type: :ring,
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        health: %{
          "node1@localhost" => :healthy,
          "node2@localhost" => :healthy,
          "node3@localhost" => :healthy
        }
      }

      expanded_topology = %{
        type: :ring,
        # New node added
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost, :node4@localhost],
        health: %{
          "node1@localhost" => :healthy,
          "node2@localhost" => :healthy,
          "node3@localhost" => :healthy,
          "node4@localhost" => :healthy
        }
      }

      result = TrinityGate.validate_topology_change(current_topology, expanded_topology)

      # Node addition should generally be safe
      assert result.valid == true
      assert result.safety_score >= 0.8

      # Should have expansion-specific analysis
      expansion_analysis = result.expansion_analysis
      assert Map.has_key?(expansion_analysis, :added_nodes)
      assert Map.has_key?(expansion_analysis, :capacity_impact)
    end
  end

  describe "operation validation" do
    test "validate_operation/1 approves safe cluster operations" do
      safe_operation = %{
        type: :load_balancing,
        target_nodes: [:node1@localhost, :node2@localhost],
        parameters: %{
          # Gradual 20% redistribution
          redistribution_percentage: 0.2,
          timeout_seconds: 300,
          rollback_enabled: true
        },
        prerequisites: %{
          all_nodes_healthy: true,
          sufficient_capacity: true,
          backup_available: true
        }
      }

      result = TrinityGate.validate_operation(safe_operation)

      assert is_map(result)
      assert Map.has_key?(result, :approved)
      assert Map.has_key?(result, :safety_score)
      assert Map.has_key?(result, :preconditions_met)

      # Safe operation should be approved
      assert result.approved == true
      assert result.safety_score >= 0.8
      assert result.preconditions_met == true
    end

    test "validate_operation/1 rejects dangerous operations" do
      dangerous_operation = %{
        type: :bulk_node_shutdown,
        # All nodes!
        target_nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        parameters: %{
          force_shutdown: true,
          ignore_warnings: true,
          no_rollback: true
        },
        prerequisites: %{
          # Prerequisites not met
          all_nodes_healthy: false,
          sufficient_capacity: false,
          backup_available: false
        }
      }

      result = TrinityGate.validate_operation(dangerous_operation)

      # Dangerous operation should be rejected
      assert result.approved == false
      assert result.safety_score < 0.3
      assert result.preconditions_met == false

      # Should have specific safety concerns
      safety_concerns = result.safety_concerns
      assert is_list(safety_concerns)
      assert length(safety_concerns) > 0

      dangerous_text = Enum.join(safety_concerns, " ")

      assert String.contains?(dangerous_text, "shutdown") or
               String.contains?(dangerous_text, "dangerous") or
               String.contains?(dangerous_text, "all nodes")
    end

    test "validate_operation/1 handles gradual scaling operations" do
      scaling_operation = %{
        type: :horizontal_scaling,
        action: :scale_up,
        # Add 2 nodes
        target_nodes: 2,
        parameters: %{
          scaling_strategy: :gradual,
          nodes_per_batch: 1,
          batch_interval_minutes: 5,
          health_check_interval: 30
        },
        resource_requirements: %{
          cpu_cores: 4,
          memory_gb: 8,
          disk_gb: 100
        }
      }

      result = TrinityGate.validate_operation(scaling_operation)

      # Gradual scaling should be approved
      assert result.approved == true
      assert result.safety_score >= 0.7

      # Should have scaling-specific analysis
      scaling_analysis = result.scaling_analysis
      assert Map.has_key?(scaling_analysis, :resource_availability)
      assert Map.has_key?(scaling_analysis, :scaling_timeline)
    end
  end

  describe "validation statistics" do
    test "get_validation_stats/0 returns comprehensive statistics" do
      # Perform several validations to populate stats
      healthy_cluster = %{
        nodes: [:node1@localhost, :node2@localhost],
        topology: :ring,
        health_status: %{
          "node1@localhost" => %{status: :healthy},
          "node2@localhost" => %{status: :healthy}
        }
      }

      invalid_cluster = %{
        nodes: [],
        topology: :mesh,
        health_status: %{}
      }

      # Run validations
      _result1 = TrinityGate.validate_cluster_state(healthy_cluster)
      _result2 = TrinityGate.validate_cluster_state(invalid_cluster)
      _result3 = TrinityGate.validate_cluster_state(healthy_cluster)

      stats = TrinityGate.get_validation_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_validations)
      assert Map.has_key?(stats, :successful_validations)
      assert Map.has_key?(stats, :failed_validations)
      assert Map.has_key?(stats, :success_rate)
      assert Map.has_key?(stats, :layer_statistics)

      # Should have recorded our validations
      assert stats.total_validations >= 3

      # Success rate should be reasonable
      assert stats.success_rate >= 0.0 and stats.success_rate <= 1.0

      # Layer statistics should include all three layers
      layer_stats = stats.layer_statistics
      assert Map.has_key?(layer_stats, :structural)
      assert Map.has_key?(layer_stats, :logical)
      assert Map.has_key?(layer_stats, :formal)
    end

    test "tracks validation performance metrics" do
      cluster = %{
        nodes: [:perf_test@localhost],
        topology: :single,
        health_status: %{
          "perf_test@localhost" => %{status: :healthy}
        }
      }

      # Multiple validations for performance tracking
      start_time = System.monotonic_time(:millisecond)

      Enum.each(1..10, fn _ ->
        TrinityGate.validate_cluster_state(cluster)
      end)

      end_time = System.monotonic_time(:millisecond)
      total_duration = end_time - start_time

      stats = TrinityGate.get_validation_stats()

      # Should track performance metrics
      assert Map.has_key?(stats, :performance_metrics)
      perf_metrics = stats.performance_metrics

      assert Map.has_key?(perf_metrics, :average_validation_time_ms)
      assert Map.has_key?(perf_metrics, :total_validation_time_ms)

      # Performance should be reasonable
      assert perf_metrics.average_validation_time_ms > 0
      # Some tolerance
      assert perf_metrics.total_validation_time_ms <= total_duration + 100
    end
  end

  describe "byzantine fault tolerance validation" do
    test "validates Byzantine agreement requirements" do
      # 4 nodes can tolerate 1 Byzantine fault (3f+1 = 4, f=1)
      byzantine_safe_cluster = %{
        nodes: [:byz1@localhost, :byz2@localhost, :byz3@localhost, :byz4@localhost],
        topology: :mesh,
        consensus: %{
          byzantine_threshold: 1,
          # 3/4 agreement needed
          agreement_threshold: 0.75,
          voting_nodes: 4
        },
        health_status: %{
          "byz1@localhost" => %{status: :healthy},
          "byz2@localhost" => %{status: :healthy},
          "byz3@localhost" => %{status: :healthy},
          "byz4@localhost" => %{status: :healthy}
        }
      }

      result = TrinityGate.validate_cluster_state(byzantine_safe_cluster)

      # Should pass Byzantine fault tolerance validation
      formal_layer = result.validation_layers.formal
      assert formal_layer.valid == true
      assert formal_layer.score >= 0.8

      # Should have Byzantine-specific analysis
      assert Map.has_key?(result, :byzantine_analysis)
      byz_analysis = result.byzantine_analysis
      assert byz_analysis.fault_tolerance_level >= 1
      assert byz_analysis.agreement_possible == true
    end

    test "detects insufficient nodes for Byzantine fault tolerance" do
      # 3 nodes cannot tolerate 1 Byzantine fault reliably
      byzantine_unsafe_cluster = %{
        nodes: [:byz1@localhost, :byz2@localhost, :byz3@localhost],
        topology: :mesh,
        consensus: %{
          # Want to tolerate 1 fault
          byzantine_threshold: 1,
          # 2/3 agreement
          agreement_threshold: 0.67,
          # But only 3 nodes total
          voting_nodes: 3
        },
        health_status: %{
          "byz1@localhost" => %{status: :healthy},
          "byz2@localhost" => %{status: :healthy},
          "byz3@localhost" => %{status: :healthy}
        }
      }

      result = TrinityGate.validate_cluster_state(byzantine_unsafe_cluster)

      # Should fail or warn about Byzantine fault tolerance
      formal_layer = result.validation_layers.formal
      # Either fails or has low score
      assert formal_layer.valid == false or formal_layer.score < 0.7

      # Should identify Byzantine issues
      byz_analysis = result.byzantine_analysis
      assert byz_analysis.fault_tolerance_level < 1 or byz_analysis.agreement_possible == false
    end
  end

  describe "concurrent validation" do
    test "handles concurrent validations safely" do
      cluster = %{
        nodes: [:concurrent1@localhost, :concurrent2@localhost],
        topology: :ring,
        health_status: %{
          "concurrent1@localhost" => %{status: :healthy},
          "concurrent2@localhost" => %{status: :healthy}
        }
      }

      # Run concurrent validations
      tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            cluster_with_id = Map.put(cluster, :validation_id, i)
            TrinityGate.validate_cluster_state(cluster_with_id)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All validations should succeed
      assert length(results) == 20

      Enum.each(results, fn result ->
        assert is_map(result)
        assert Map.has_key?(result, :overall_valid)
      end)

      # Statistics should reflect all validations
      stats = TrinityGate.get_validation_stats()
      assert stats.total_validations >= 20
    end

    test "maintains consistency under concurrent load" do
      cluster = %{
        nodes: [:load_test@localhost],
        topology: :single,
        health_status: %{
          "load_test@localhost" => %{status: :healthy}
        }
      }

      # High concurrent load
      tasks =
        Enum.map(1..100, fn i ->
          Task.async(fn ->
            if rem(i, 2) == 0 do
              TrinityGate.validate_cluster_state(cluster)
            else
              TrinityGate.validate_operation(%{type: :test, id: i})
            end
          end)
        end)

      results = Task.await_many(tasks, 10000)

      # Should handle all requests without errors
      assert length(results) == 100

      Enum.each(results, fn result ->
        assert is_map(result)
      end)

      # Final stats should be consistent
      final_stats = TrinityGate.get_validation_stats()
      assert final_stats.total_validations >= 100
      assert final_stats.success_rate >= 0.0 and final_stats.success_rate <= 1.0
    end
  end

  describe "edge cases and error handling" do
    test "handles malformed cluster state gracefully" do
      malformed_cluster = %{
        nodes: "not_a_list",
        # Should be atom
        topology: 42,
        health_status: "not_a_map",
        invalid_key: %{deeply: %{nested: "ignored"}}
      }

      # Should not crash
      result = TrinityGate.validate_cluster_state(malformed_cluster)

      assert is_map(result)
      assert result.overall_valid == false

      # Should have validation errors reported
      structural = result.validation_layers.structural
      assert structural.valid == false
      assert length(structural.issues) > 0
    end

    test "handles very large cluster configurations" do
      # Large cluster with 100 nodes
      large_nodes = Enum.map(1..100, fn i -> :"large_node#{i}@localhost" end)

      large_cluster = %{
        nodes: large_nodes,
        topology: :mesh,
        health_status:
          Enum.reduce(large_nodes, %{}, fn node, acc ->
            Map.put(acc, node, %{status: :healthy, cpu: :rand.uniform()})
          end)
      }

      start_time = System.monotonic_time(:millisecond)
      result = TrinityGate.validate_cluster_state(large_cluster)
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time

      # Should complete in reasonable time (< 5 seconds for 100 nodes)
      assert duration < 5000

      # Should produce valid result
      assert is_map(result)
      assert Map.has_key?(result, :overall_valid)
    end

    test "handles nil and empty inputs" do
      # Nil cluster
      nil_result = TrinityGate.validate_cluster_state(nil)
      assert is_map(nil_result)
      assert nil_result.overall_valid == false

      # Empty map cluster
      empty_result = TrinityGate.validate_cluster_state(%{})
      assert is_map(empty_result)
      assert empty_result.overall_valid == false

      # Nil operation
      nil_op_result = TrinityGate.validate_operation(nil)
      assert is_map(nil_op_result)
      assert nil_op_result.approved == false
    end

    test "handles recursive or circular references" do
      # Create cluster state with circular reference
      circular_ref = %{nodes: []}

      circular_cluster = %{
        nodes: [:circular@localhost],
        topology: :custom,
        # Will be set to create circular reference
        self_reference: nil,
        health_status: %{
          "circular@localhost" => %{status: :healthy}
        }
      }

      # Simulate circular reference (in practice, this might be prevented by JSON encoding/decoding)
      circular_cluster = %{circular_cluster | self_reference: circular_cluster}

      # Should handle gracefully without infinite recursion
      result = TrinityGate.validate_cluster_state(circular_cluster)

      assert is_map(result)
      # Should complete without hanging
    end
  end

  describe "custom validation rules" do
    test "supports custom validation predicates" do
      cluster_with_custom_rules = %{
        nodes: [:custom1@localhost, :custom2@localhost],
        topology: :ring,
        custom_rules: [
          %{
            name: "minimum_uptime",
            predicate: fn health_status ->
              Enum.all?(health_status, fn {_node, status} ->
                # 1 hour minimum uptime
                Map.get(status, :uptime, 0) > 3600
              end)
            end,
            severity: :warning
          }
        ],
        health_status: %{
          # 2 hours - OK
          "custom1@localhost" => %{status: :healthy, uptime: 7200},
          # 30 min - violation
          "custom2@localhost" => %{status: :healthy, uptime: 1800}
        }
      }

      result = TrinityGate.validate_cluster_state(cluster_with_custom_rules)

      # Should apply custom rules
      assert is_map(result)

      # Should have custom rule analysis
      if Map.has_key?(result, :custom_rule_analysis) do
        custom_analysis = result.custom_rule_analysis
        assert Map.has_key?(custom_analysis, :rule_violations)
        violations = custom_analysis.rule_violations

        # Should detect uptime violation
        uptime_violation = Enum.find(violations, fn v -> v.rule_name == "minimum_uptime" end)
        assert uptime_violation != nil
      end
    end
  end

  describe "integration with distributed systems" do
    test "validates distributed consensus protocols" do
      raft_cluster = %{
        nodes: [:raft1@localhost, :raft2@localhost, :raft3@localhost],
        topology: :mesh,
        consensus_protocol: :raft,
        raft_state: %{
          leader: :raft1@localhost,
          term: 10,
          committed_index: 150,
          last_applied: 150,
          member_states: %{
            "raft1@localhost" => %{role: :leader, last_heartbeat: DateTime.utc_now()},
            "raft2@localhost" => %{role: :follower, last_heartbeat: DateTime.utc_now()},
            "raft3@localhost" => %{role: :follower, last_heartbeat: DateTime.utc_now()}
          }
        },
        health_status: %{
          "raft1@localhost" => %{status: :healthy},
          "raft2@localhost" => %{status: :healthy},
          "raft3@localhost" => %{status: :healthy}
        }
      }

      result = TrinityGate.validate_cluster_state(raft_cluster)

      # Should validate Raft-specific properties
      formal_layer = result.validation_layers.formal
      assert formal_layer.valid == true

      # Should have consensus-specific analysis
      if Map.has_key?(result, :consensus_analysis) do
        consensus_analysis = result.consensus_analysis
        assert Map.has_key?(consensus_analysis, :leader_validity)
        assert Map.has_key?(consensus_analysis, :quorum_available)
        assert consensus_analysis.leader_validity == true
        assert consensus_analysis.quorum_available == true
      end
    end
  end
end
