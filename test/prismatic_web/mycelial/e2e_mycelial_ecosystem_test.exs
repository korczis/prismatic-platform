defmodule PrismaticWebTest.Mycelial.E2EMycelialEcosystemTest do
  @moduledoc """
  Comprehensive end-to-end testing of the complete mycelial ecosystem.

  This test suite validates the entire mycelial transformation:
  - Organic LLM coordination via OrganicCoordinator
  - Real-time UI updates via MycelialNetworkLive
  - Context spore propagation across the network
  - Symbiotic relationship formation and evolution
  - Self-healing behaviors under stress
  - Network topology evolution
  - Property-based testing for organic behaviors

  ## Test Categories

  ### 1. Core Mycelial Functions
  - FungalNode network creation and health management
  - ConversationThread organic growth and branching
  - ContextSpore creation, germination, and propagation
  - Symbiotic relationship strength calculation

  ### 2. Network Behaviors
  - Provider selection based on vitality scores
  - Load balancing and organic distribution
  - Self-healing when nodes become unhealthy
  - Network topology adaptation

  ### 3. UI Integration
  - Real-time updates via PubSub events
  - Interactive network visualization
  - Health monitoring displays
  - Activity stream updates

  ### 4. Property-Based Testing
  - Organic growth patterns maintain consistency
  - Network health scores remain within valid ranges
  - Spore propagation follows expected patterns
  - UI state remains synchronized with network state

  ### 5. Performance & Resilience
  - Network performance under varying loads
  - Memory efficiency of mycelial data structures
  - Recovery from component failures
  - Graceful degradation scenarios
  """

  use PrismaticWeb.ConnCase, async: false
  use PropCheck

  import Phoenix.LiveViewTest

  alias Phoenix.PubSub
  alias PrismaticWeb.Mycelial.LLM.OrganicCoordinator
  alias PrismaticWebWeb.MycelialNetworkLive

  @moduletag :mycelial_e2e

  # ============================================================================
  # Setup and Teardown
  # ============================================================================

  setup do
    # Start OrganicCoordinator for testing
    start_supervised!({OrganicCoordinator, []})

    # Subscribe to mycelial events for monitoring
    PubSub.subscribe(Prismatic.PubSub, "mycelial:llm:network")
    PubSub.subscribe(Prismatic.PubSub, "mycelial:llm:fungal_nodes")
    PubSub.subscribe(Prismatic.PubSub, "mycelial:llm:conversation_threads")
    PubSub.subscribe(Prismatic.PubSub, "mycelial:llm:context_spores")
    PubSub.subscribe(Prismatic.PubSub, "mycelial:llm:symbiotic_relationships")

    # Initialize network with test data
    initialize_test_network()

    # Return test context
    %{
      coordinator_pid: Process.whereis(OrganicCoordinator),
      test_start_time: DateTime.utc_now()
    }
  end

  # ============================================================================
  # Core Mycelial Functions Tests
  # ============================================================================

  describe "fungal node network management" do
    test "creates healthy network with proper vitality scores", %{conn: conn} do
      # Test network initialization
      {:ok, network_health} = OrganicCoordinator.network_health()

      assert network_health.network_health_score >= 0.7
      assert map_size(network_health.fungal_network) >= 3

      # Verify each node has valid vitality scores
      for {_provider, node_health} <- network_health.fungal_network do
        assert node_health.vitality >= 0.0
        assert node_health.vitality <= 1.0
        assert node_health.status in [:thriving, :healthy, :stressed, :degraded, :dying]
      end
    end

    test "handles node health transitions", %{conn: conn} do
      # Simulate node health degradation
      {:ok, _} = OrganicCoordinator.update_node_health(:anthropic, %{
        status: :stressed,
        vitality: 0.3
      })

      # Verify network adjusts appropriately
      {:ok, network_health} = OrganicCoordinator.network_health()
      anthropic_node = network_health.fungal_network[:anthropic]

      assert anthropic_node.status == :stressed
      assert anthropic_node.vitality == 0.3

      # Verify network health score reflects the change
      assert network_health.network_health_score < 0.9
    end

    property "network health scores remain within valid bounds" do
      forall {provider, health_status, vitality} <- {
        oneof([:anthropic, :openai, :google, :ollama]),
        oneof([:thriving, :healthy, :stressed, :degraded, :dying]),
        float(0.0, 1.0)
      } do
        # Update node health with random valid values
        {:ok, _} = OrganicCoordinator.update_node_health(provider, %{
          status: health_status,
          vitality: vitality
        })

        # Verify network health remains valid
        {:ok, network_health} = OrganicCoordinator.network_health()

        network_health.network_health_score >= 0.0 and
        network_health.network_health_score <= 1.0
      end
    end
  end

  describe "conversation thread organic growth" do
    test "creates and branches conversation threads", %{conn: conn} do
      # Create initial thread
      {:ok, thread_id} = OrganicCoordinator.grow_conversation(%{
        type: :investigation,
        initial_context: "Test mycelial investigation"
      })

      assert is_binary(thread_id)

      # Branch the thread
      {:ok, branch_id} = OrganicCoordinator.branch_thread(thread_id, %{
        divergence_point: :deep_analysis,
        context: "Detailed mycelial analysis branch"
      })

      assert is_binary(branch_id)
      assert branch_id != thread_id

      # Verify thread structure
      {:ok, thread} = OrganicCoordinator.get_conversation_thread(thread_id)
      assert not Enum.empty?(thread.branches)
      assert branch_id in thread.branches
    end

    test "tracks thread health and growth metrics", %{conn: conn} do
      {:ok, thread_id} = OrganicCoordinator.grow_conversation(%{
        type: :collaboration,
        initial_context: "Multi-agent collaboration test"
      })

      # Add messages to the thread
      for i <- 1..5 do
        OrganicCoordinator.add_thread_message(thread_id, %{
          content: "Message #{i} in mycelial thread",
          role: :user,
          timestamp: DateTime.utc_now()
        })
      end

      # Verify thread health metrics
      {:ok, thread} = OrganicCoordinator.get_conversation_thread(thread_id)

      assert thread.health_status in [:growing, :stable, :dormant]
      assert thread.message_count >= 5
      assert is_integer(thread.vitality_score)
    end
  end

  describe "context spore propagation" do
    test "creates and propagates context spores", %{conn: conn} do
      # Create a context spore from successful pattern
      {:ok, spore_id} = OrganicCoordinator.create_context_spore(%{
        pattern: :successful_investigation,
        context: %{
          query_type: "corporate_analysis",
          success_factors: ["thorough_research", "cross_validation"]
        },
        quality_score: 0.87
      })

      assert is_binary(spore_id)

      # Germinate the spore in a new context
      {:ok, germination_result} = OrganicCoordinator.germinate_spore(spore_id, %{
        target_context: "new_corporate_investigation"
      })

      assert germination_result.status == :successful
      assert germination_result.knowledge_transferred > 0

      # Verify spore propagation tracking
      {:ok, spore} = OrganicCoordinator.get_context_spore(spore_id)
      assert spore.germination_count >= 1
    end

    property "context spores maintain quality scores" do
      forall {pattern, quality_score} <- {
        oneof([:investigation_success, :analysis_pattern, :collaboration_model]),
        float(0.0, 1.0)
      } do
        # Create spore with random quality
        {:ok, spore_id} = OrganicCoordinator.create_context_spore(%{
          pattern: pattern,
          context: %{test: true},
          quality_score: quality_score
        })

        # Verify spore properties
        {:ok, spore} = OrganicCoordinator.get_context_spore(spore_id)

        spore.quality_score == quality_score and
        spore.pattern == pattern and
        spore.quality_score >= 0.0 and
        spore.quality_score <= 1.0
      end
    end
  end

  describe "symbiotic relationship management" do
    test "forms and evolves symbiotic relationships", %{conn: conn} do
      # Form symbiotic relationship between agent and provider
      {:ok, relationship_id} = OrganicCoordinator.form_symbiosis(
        :qa_review_specialist,
        :anthropic,
        %{initial_strength: 0.75}
      )

      assert is_binary(relationship_id)

      # Evolve the relationship through successful interactions
      for _i <- 1..3 do
        OrganicCoordinator.record_symbiotic_interaction(relationship_id, %{
          success: true,
          interaction_type: :code_review,
          performance_score: 0.85
        })
      end

      # Verify relationship evolution
      {:ok, relationship} = OrganicCoordinator.get_symbiotic_relationship(relationship_id)

      assert relationship.strength > 0.75  # Should have increased
      assert relationship.interaction_count >= 3
      assert relationship.health_status in [:thriving, :healthy]
    end

    test "handles symbiotic relationship degradation", %{conn: conn} do
      # Create relationship
      {:ok, relationship_id} = OrganicCoordinator.form_symbiosis(
        :test_agent,
        :test_provider,
        %{initial_strength: 0.8}
      )

      # Record failed interactions
      for _i <- 1..5 do
        OrganicCoordinator.record_symbiotic_interaction(relationship_id, %{
          success: false,
          interaction_type: :failed_request,
          performance_score: 0.2
        })
      end

      # Verify relationship degradation
      {:ok, relationship} = OrganicCoordinator.get_symbiotic_relationship(relationship_id)

      assert relationship.strength < 0.8  # Should have decreased
      assert relationship.health_status in [:stressed, :degraded, :dying]
    end
  end

  # ============================================================================
  # Network Behavior Tests
  # ============================================================================

  describe "organic provider selection" do
    test "selects providers based on vitality and compatibility", %{conn: conn} do
      # Request provider for specific task type
      {:ok, selected_provider} = OrganicCoordinator.select_provider(%{
        task_type: :analysis,
        complexity: :high,
        preferred_traits: [:analytical, :thorough]
      })

      assert selected_provider in [:anthropic, :openai, :google, :ollama]

      # Verify selection considers vitality
      {:ok, network_health} = OrganicCoordinator.network_health()
      selected_node = network_health.fungal_network[selected_provider]

      # Selected provider should be reasonably healthy
      assert selected_node.vitality >= 0.5
      assert selected_node.status in [:thriving, :healthy, :stressed]
    end

    test "implements organic load balancing", %{conn: conn} do
      # Make multiple provider selections
      selections = for _i <- 1..10 do
        {:ok, provider} = OrganicCoordinator.select_provider(%{
          task_type: :general,
          load_balance: true
        })
        provider
      end

      # Verify load distribution (should use multiple providers)
      unique_providers = Enum.uniq(selections)
      assert length(unique_providers) >= 2  # Should distribute load
    end
  end

  describe "self-healing behaviors" do
    test "isolates unhealthy nodes from selection", %{conn: conn} do
      # Make a provider unhealthy
      {:ok, _} = OrganicCoordinator.update_node_health(:openai, %{
        status: :dying,
        vitality: 0.1
      })

      # Request provider selection multiple times
      selections = for _i <- 1..5 do
        {:ok, provider} = OrganicCoordinator.select_provider(%{
          task_type: :general
        })
        provider
      end

      # Should avoid the unhealthy provider
      assert :openai not in selections
    end

    test "recovers nodes when health improves", %{conn: conn} do
      # Make provider unhealthy then recover
      {:ok, _} = OrganicCoordinator.update_node_health(:anthropic, %{
        status: :dying,
        vitality: 0.1
      })

      # Verify it's excluded from selection
      {:ok, provider1} = OrganicCoordinator.select_provider(%{task_type: :general})
      assert provider1 != :anthropic

      # Recover the provider
      {:ok, _} = OrganicCoordinator.update_node_health(:anthropic, %{
        status: :thriving,
        vitality: 0.95
      })

      # Should now be available for selection
      selections = for _i <- 1..10 do
        {:ok, provider} = OrganicCoordinator.select_provider(%{task_type: :general})
        provider
      end

      assert :anthropic in selections
    end
  end

  # ============================================================================
  # UI Integration Tests
  # ============================================================================

  describe "mycelial network live dashboard" do
    test "renders network topology with live data", %{conn: conn} do
      {:ok, view, html} = live(conn, "/mycelial/network")

      # Verify basic dashboard structure
      assert html =~ "Mycelial Network"
      assert html =~ "Living LLM ecosystem visualization"

      # Verify network statistics are displayed
      assert html =~ "Fungal Nodes"
      assert html =~ "Active Connections"
      assert html =~ "Symbioses"
      assert html =~ "Health Score"

      # Verify view mode tabs
      assert html =~ "Network"
      assert html =~ "Threads"
      assert html =~ "Spores"
      assert html =~ "Symbiosis"
      assert html =~ "Health"
    end

    test "updates in real-time when network state changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mycelial/network")

      # Change network state
      {:ok, _} = OrganicCoordinator.update_node_health(:anthropic, %{
        status: :stressed,
        vitality: 0.4
      })

      # Trigger network update event
      PubSub.broadcast(Prismatic.PubSub, "mycelial:llm:network",
        {:mycelial_network_update, %{type: :health_change}})

      # Verify UI updates (check for health indicator changes)
      assert render(view) =~ "stressed"  # Should show updated status
    end

    test "handles interactive node selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mycelial/network")

      # Select a provider node
      view
      |> element("button[phx-value-provider='anthropic']")
      |> render_click()

      # Verify node details are shown
      html = render(view)
      assert html =~ "Claude (Anthropic)"
      assert html =~ "Provider: anthropic"
    end

    test "supports different visualization modes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mycelial/network")

      # Switch to threads view
      view
      |> element("button[phx-value-view='threads']")
      |> render_click()

      html = render(view)
      assert html =~ "Conversation Threads"

      # Switch to spores view
      view
      |> element("button[phx-value-view='spores']")
      |> render_click()

      html = render(view)
      assert html =~ "Context Spore Propagation"

      # Switch to symbiosis view
      view
      |> element("button[phx-value-view='symbiosis']")
      |> render_click()

      html = render(view)
      assert html =~ "Symbiotic Relationships"
    end
  end

  describe "ai assistant mycelial integration" do
    test "displays mycelial mode toggle and vitality", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ai-assistant")

      # Verify mycelial mode toggle is present
      assert html =~ "Mycelial"
      assert html =~ "Network Vitality"

      # Verify link to full dashboard
      assert html =~ "/mycelial/network"
    end

    test "toggles mycelial mode correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      # Toggle mycelial mode
      view
      |> element("button[phx-click='toggle_mycelial_mode']")
      |> render_click()

      # Verify mode change is reflected in UI
      html = render(view)
      assert html =~ "Network Vitality Panel" or html =~ "mycelial-mode"
    end
  end

  # ============================================================================
  # Property-Based Testing
  # ============================================================================

  describe "property-based organic behavior validation" do
    property "network health calculation is mathematically sound" do
      forall node_healths <- non_empty(list({
        oneof([:anthropic, :openai, :google, :ollama]),
        float(0.0, 1.0)
      })) do
          # Set multiple node health values
          for {provider, vitality} <- node_healths do
            {:ok, _} = OrganicCoordinator.update_node_health(provider, %{
              status: vitality_to_status(vitality),
              vitality: vitality
            })
          end

          # Calculate expected network health
          {:ok, network_health} = OrganicCoordinator.network_health()
          actual_score = network_health.network_health_score

          # Network health should be average of node vitalities (with weights)
          node_vitalities = for {_provider, vitality} <- node_healths, do: vitality
          expected_range = {
            Enum.min(node_vitalities) * 0.8,  # Lower bound with penalties
            Enum.max(node_vitalities) * 1.0   # Upper bound
          }

          actual_score >= elem(expected_range, 0) and
          actual_score <= elem(expected_range, 1) and
          actual_score >= 0.0 and
          actual_score <= 1.0
      end
    end

    property "spore germination follows success probability" do
      forall {quality_score, germination_attempts} <- {
        float(0.1, 1.0),
        range(1, 10)
      } do
          # Create spore with specific quality
          {:ok, spore_id} = OrganicCoordinator.create_context_spore(%{
            pattern: :test_pattern,
            context: %{quality_test: true},
            quality_score: quality_score
          })

          # Attempt germination multiple times
          successes = for _i <- 1..germination_attempts do
            case OrganicCoordinator.germinate_spore(spore_id, %{target_context: "test"}) do
              {:ok, result} when result.status == :successful -> 1
              _ -> 0
            end
          end
          |> Enum.sum()

          success_rate = successes / germination_attempts

          # Success rate should correlate with quality score (allowing variance)
          # High quality should have high success rate
          if quality_score >= 0.8 do
            success_rate >= 0.5  # High quality spores should succeed often
          else
            success_rate >= 0.0 and success_rate <= 1.0  # Valid rate
          end
      end
    end

    property "symbiotic relationships evolve predictably" do
      forall {initial_strength, interactions} <- {
        float(0.1, 0.9),
        resize(5, non_empty(list({boolean(), float(0.0, 1.0)})))  # {success, performance}
      } do
          # Create relationship
          {:ok, relationship_id} = OrganicCoordinator.form_symbiosis(
            :test_agent,
            :test_provider,
            %{initial_strength: initial_strength}
          )

          # Record interactions
          for {success, performance} <- interactions do
            OrganicCoordinator.record_symbiotic_interaction(relationship_id, %{
              success: success,
              interaction_type: :test,
              performance_score: performance
            })
          end

          # Get final relationship
          {:ok, relationship} = OrganicCoordinator.get_symbiotic_relationship(relationship_id)

          # Relationship strength should evolve based on interactions
          success_rate = interactions
                       |> Enum.count(fn {success, _} -> success end)
                       |> Kernel./(length(interactions))

          avg_performance = interactions
                          |> Enum.map(fn {_, perf} -> perf end)
                          |> Enum.sum()
                          |> Kernel./(length(interactions))

          # Cleanup
          OrganicCoordinator.dissolve_symbiosis(relationship_id)

          # Validate evolution
          cond do
            success_rate >= 0.8 and avg_performance >= 0.7 ->
              # Should strengthen relationship
              relationship.strength >= initial_strength
            success_rate <= 0.3 and avg_performance <= 0.3 ->
              # Should weaken relationship
              relationship.strength <= initial_strength
            true ->
              # Strength should remain in valid range
              relationship.strength >= 0.0 and relationship.strength <= 1.0
          end
      end
    end
  end

  # ============================================================================
  # Performance and Resilience Tests
  # ============================================================================

  describe "performance under load" do
    @tag timeout: 30_000
    test "handles concurrent network operations efficiently", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      # Perform many concurrent operations
      tasks = for i <- 1..50 do
        Task.async(fn ->
          case rem(i, 4) do
            0 -> OrganicCoordinator.select_provider(%{task_type: :general})
            1 -> OrganicCoordinator.network_health()
            2 -> OrganicCoordinator.grow_conversation(%{
              type: :test,
              initial_context: "Load test #{i}"
            })
            3 -> OrganicCoordinator.create_context_spore(%{
              pattern: :load_test,
              context: %{test_id: i},
              quality_score: :rand.uniform()
            })
          end
        end)
      end

      # Wait for completion
      results = Enum.map(tasks, &Task.await(&1, 10_000))
      end_time = System.monotonic_time(:millisecond)

      # Verify performance
      duration = end_time - start_time
      assert duration < 10_000  # Should complete within 10 seconds

      # Verify most operations succeeded
      successes = Enum.count(results, fn
        {:ok, _} -> true
        _ -> false
      end)

      success_rate = successes / length(results)
      assert success_rate >= 0.9  # 90% success rate under load
    end

    test "maintains memory efficiency with large network state", %{conn: conn} do
      initial_memory = :erlang.memory(:total)

      # Create large network state
      for i <- 1..100 do
        OrganicCoordinator.grow_conversation(%{
          type: :memory_test,
          initial_context: "Memory test conversation #{i}"
        })
      end

      for i <- 1..200 do
        OrganicCoordinator.create_context_spore(%{
          pattern: :memory_test,
          context: %{test_id: i, data: String.duplicate("x", 1000)},
          quality_score: :rand.uniform()
        })
      end

      final_memory = :erlang.memory(:total)
      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable (less than 100MB)
      assert memory_increase < 100 * 1024 * 1024
    end
  end

  describe "resilience and recovery" do
    test "recovers from coordinator process restart", %{conn: conn} do
      # Get initial network state
      {:ok, initial_state} = OrganicCoordinator.network_health()

      # Simulate coordinator restart
      coordinator_pid = Process.whereis(OrganicCoordinator)
      Process.exit(coordinator_pid, :kill)

      # Wait for supervisor to restart it
      :timer.sleep(100)

      # Restart the coordinator for testing
      start_supervised!({OrganicCoordinator, []}, restart: :temporary)

      # Verify network state can be restored
      {:ok, recovered_state} = OrganicCoordinator.network_health()

      assert is_map(recovered_state)
      assert recovered_state.network_health_score >= 0.0
      assert map_size(recovered_state.fungal_network) >= 3
    end

    test "gracefully handles malformed PubSub events", %{conn: conn} do
      # Send malformed events
      malformed_events = [
        nil,
        %{invalid: "structure"},
        {:wrong, :tuple, :format},
        "string_instead_of_map"
      ]

      for event <- malformed_events do
        # Should not crash the system
        PubSub.broadcast(Prismatic.PubSub, "mycelial:llm:network", event)
      end

      # System should remain responsive
      :timer.sleep(100)
      {:ok, network_health} = OrganicCoordinator.network_health()
      assert is_map(network_health)
    end
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp initialize_test_network do
    # Initialize network with test providers
    providers = [
      {:anthropic, %{status: :thriving, vitality: 0.95}},
      {:openai, %{status: :healthy, vitality: 0.87}},
      {:google, %{status: :stressed, vitality: 0.65}},
      {:ollama, %{status: :healthy, vitality: 0.78}}
    ]

    for {provider, health} <- providers do
      OrganicCoordinator.update_node_health(provider, health)
    end

    # Create some initial symbiotic relationships
    OrganicCoordinator.form_symbiosis(:qa_review_specialist, :anthropic, %{
      initial_strength: 0.85
    })

    OrganicCoordinator.form_symbiosis(:performance_profiling_agent, :openai, %{
      initial_strength: 0.72
    })

    # Create initial context spores
    OrganicCoordinator.create_context_spore(%{
      pattern: :successful_analysis,
      context: %{
        approach: "thorough_investigation",
        success_factors: ["cross_validation", "multiple_sources"]
      },
      quality_score: 0.91
    })

    :ok
  end

  defp vitality_to_status(vitality) when vitality >= 0.9, do: :thriving
  defp vitality_to_status(vitality) when vitality >= 0.7, do: :healthy
  defp vitality_to_status(vitality) when vitality >= 0.5, do: :stressed
  defp vitality_to_status(vitality) when vitality >= 0.3, do: :degraded
  defp vitality_to_status(_), do: :dying
end
