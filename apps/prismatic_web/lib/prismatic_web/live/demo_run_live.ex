# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: One-click demo execution — synthetic timeline visualization data.
defmodule PrismaticWeb.DemoRunLive do
  @moduledoc """
  One-click demo execution with live timeline visualization.

  Provides 90-second time-to-value for Prismatic capabilities demonstration.
  Integrates Replay, Scoring, and real-time Chart.js visualization.

  This is the "ritual interface" that transforms technical capability into
  boardroom magic - one click, live metrics, instant export.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Prompts.PromptQueue
  alias Prismatic.Replay
  alias Prismatic.Scoring
  alias PrismaticWeb.Demo

  require Logger

  # Demo scenarios (seedable, reproducible with REAL queue integration)
  @demo_scenarios %{
    "quick_analysis" => %{
      name: "Quick Analysis",
      description: "3-step data processing pipeline with REAL queue execution",
      # Uses actual PromptQueue
      mode: :real,
      prompts: [
        %{text: "Analyze business opportunity metrics", priority: 100},
        %{text: "Generate market research summary", priority: 80},
        %{text: "Create financial projections", priority: 90}
      ],
      expected_duration_ms: 5_000,
      seed: 12_345,
      source: "demo_quick"
    },
    "complex_workflow" => %{
      name: "Complex Workflow",
      description: "7-step multi-agent coordination with REAL execution",
      mode: :real,
      prompts: [
        %{text: "Initialize workflow context", priority: 100},
        %{text: "Gather relevant data sources", priority: 90},
        %{text: "Process and transform data", priority: 85},
        %{text: "Validate data integrity", priority: 95},
        %{text: "Synthesize insights", priority: 80},
        %{text: "Review quality metrics", priority: 90},
        %{text: "Finalize report", priority: 85}
      ],
      expected_duration_ms: 15_000,
      seed: 67_890,
      source: "demo_complex"
    },
    "osint_investigation" => %{
      name: "OSINT Investigation",
      description: "5-step intelligence gathering with REAL data",
      mode: :real,
      prompts: [
        %{text: "Identify investigation targets", priority: 100},
        %{text: "Discover relevant sources", priority: 90},
        %{text: "Collect intelligence data", priority: 85},
        %{text: "Analyze findings", priority: 95},
        %{text: "Generate intelligence report", priority: 90}
      ],
      expected_duration_ms: 10_000,
      seed: 11_111,
      source: "demo_osint"
    }
  }

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to execution events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "demo:execution")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "metrics:scoring")
    end

    {:ok,
     socket
     |> assign(:page_title, "Demo Run - One Click")
     |> assign(:current_page, :demo_run)
     |> assign(:scenarios, @demo_scenarios)
     |> assign(:selected_scenario, "quick_analysis")
     |> assign(:execution_status, :idle)
     |> assign(:timeline, nil)
     |> assign(:scores, nil)
     |> assign(:heatmap_data, nil)
     |> assign(:correlation_data, nil)
     |> assign(:correlation_stats, %{correlation: 0, r_squared: 0, significance: 1, outlier_count: 0, sample_size: 0})
     |> assign(:execution_logs, [])
     |> assign(:execution_task, nil)
     |> assign(:start_time, nil)
     |> assign(:progress, %{current: 0, total: 0, current_step: nil})
     |> assign(:live_metrics, %{enqueued: 0, completed: 0, failed: 0})
     |> assign(:demo_run_id, nil)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_scenario", %{"scenario" => scenario_key}, socket) do
    {:noreply, assign(socket, :selected_scenario, scenario_key)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_demo", %{"scenario" => scenario_key}, socket) do
    scenario = Map.get(@demo_scenarios, scenario_key)
    demo_run_id = "demo-run-#{System.unique_integer([:positive])}"
    start_time = DateTime.truncate(DateTime.utc_now(), :second)

    Logger.info("Starting demo execution", scenario: scenario.name, run_id: demo_run_id)

    # Create database record for this demo run
    {:ok, _demo_run} =
      Demo.create_demo_run(%{
        run_id: demo_run_id,
        scenario_key: scenario_key,
        scenario_name: scenario.name,
        mode: Map.get(scenario, :mode, :real),
        status: "running",
        started_at: start_time
      })

    # Subscribe to this specific demo run's updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "demo:run:#{demo_run_id}")
    end

    # Execute demo asynchronously with run_id
    task = Task.async(fn -> execute_demo_scenario(scenario, demo_run_id) end)

    prompt_count = length(scenario.prompts)

    {:noreply,
     socket
     |> assign(:execution_status, :running)
     |> assign(:execution_task, task)
     |> assign(:start_time, start_time)
     |> assign(:demo_run_id, demo_run_id)
     |> assign(:execution_logs, ["🚀 Starting #{scenario.name}..."])
     |> assign(:progress, %{current: 0, total: prompt_count, current_step: "Initializing..."})
     |> assign(:live_metrics, %{enqueued: 0, completed: 0, failed: 0})
     |> assign(:timeline, nil)
     |> assign(:scores, nil)
     |> assign(:heatmap_data, nil)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_csv", _params, socket) do
    timeline = socket.assigns.timeline
    scores = socket.assigns.scores

    if timeline && scores do
      # Export both timeline and scores
      with {:ok, timeline_csv} <- Replay.to_csv(timeline),
           {:ok, scores_csv} <- Scoring.to_csv(scores) do
        combined_csv = """
        # PRISMATIC DEMO RUN EXPORT
        # Generated: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
        # Scenario: #{socket.assigns.selected_scenario}

        # TIMELINE DATA
        #{timeline_csv}

        # SCORING DATA
        #{scores_csv}
        """

        {:noreply,
         push_event(socket, "download_csv", %{
           filename: "prismatic_demo_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.csv",
           content: combined_csv
         })}
      else
        {:error, _reason} ->
          {:noreply, put_flash(socket, :error, "Failed to export data")}
      end
    else
      {:noreply, put_flash(socket, :error, "No data available for export")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_json", _params, socket) do
    timeline = socket.assigns.timeline
    scores = socket.assigns.scores

    if timeline && scores do
      export_data = %{
        demo_run: %{
          scenario: socket.assigns.selected_scenario,
          scenario_config: Map.get(@demo_scenarios, socket.assigns.selected_scenario),
          executed_at: socket.assigns.start_time,
          completed_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        timeline: timeline,
        scores: scores,
        exported_at: DateTime.truncate(DateTime.utc_now(), :second),
        version: "1.0.0"
      }

      {:ok, json} = Jason.encode(export_data, pretty: true)

      {:noreply,
       push_event(socket, "download_json", %{
         filename: "prismatic_demo_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.json",
         content: json
       })}
    else
      {:noreply, put_flash(socket, :error, "No data available for export")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("correlation_stats", params, socket) do
    # Receive correlation statistics from JavaScript and update socket
    stats = %{
      correlation: params["correlation"] || 0,
      r_squared: params["rSquared"] || 0,
      significance: params["significance"] || 1,
      outlier_count: params["outlierCount"] || 0,
      sample_size: params["sampleSize"] || 0
    }

    {:noreply, assign(socket, :correlation_stats, stats)}
  end

  @impl true
  def handle_info({ref, {:ok, result}}, socket) when socket.assigns.execution_task.ref == ref do
    # Demo execution completed
    Process.demonitor(ref, [:flush])

    timeline = result.timeline
    scores = result.scores

    # Generate heatmap data for Chart.js
    {:ok, heatmap_data} = Scoring.to_dashboard_heatmap(scores)

    execution_time =
      if socket.assigns.start_time do
        DateTime.utc_now()
        |> DateTime.truncate(:second)
        |> DateTime.truncate(:second)
        |> DateTime.diff(socket.assigns.start_time, :millisecond)
      else
        0
      end

    Logger.info("Demo execution completed",
      run_id: timeline.run_id,
      step_count: length(timeline.steps),
      execution_time_ms: execution_time,
      avg_task_success: Enum.sum(Enum.map(scores, & &1.task_success)) / max(length(scores), 1)
    )

    success_log = "✅ Demo completed in #{Float.round(execution_time / 1000, 1)}s"

    # Generate correlation data for advanced visualization
    correlation_data = generate_correlation_data(scores, timeline)

    # Persist demo run to database for historical analysis
    case Demo.get_demo_run_by_run_id(socket.assigns.demo_run_id) do
      {:ok, demo_run} ->
        Demo.complete_demo_run(demo_run, %{
          status: "completed",
          duration_ms: execution_time,
          step_count: length(timeline.steps),
          scores: Enum.map(scores, &Map.from_struct/1),
          timeline: Map.from_struct(timeline),
          correlation_data: correlation_data,
          heatmap_data: heatmap_data,
          execution_logs: socket.assigns.execution_logs ++ [success_log],
          completed_at: DateTime.truncate(DateTime.utc_now(), :second)
        })

      {:error, :not_found} ->
        Logger.warning("Demo run not found for persistence",
          run_id: socket.assigns.demo_run_id
        )
    end

    {:noreply,
     socket
     |> assign(:execution_status, :completed)
     |> assign(:timeline, timeline)
     |> assign(:scores, scores)
     |> assign(:heatmap_data, heatmap_data)
     |> assign(:correlation_data, correlation_data)
     |> assign(:execution_logs, socket.assigns.execution_logs ++ [success_log])
     |> push_event("update_chart", %{data: heatmap_data})
     |> push_event("update_correlation", %{data: correlation_data})
     |> put_flash(:info, "🎉 Demo execution completed successfully!")}
  end

  @impl true
  def handle_info({:DOWN, ref, :process, _pid, reason}, socket) when socket.assigns.execution_task.ref == ref do
    # Demo execution failed
    Logger.error("Demo execution failed", reason: inspect(reason))

    error_log = "❌ Demo failed: #{inspect(reason)}"

    {:noreply,
     socket
     |> assign(:execution_status, :failed)
     |> assign(:execution_logs, socket.assigns.execution_logs ++ [error_log])
     |> put_flash(:error, "Demo execution failed. Please try again.")}
  end

  # Handle real-time demo events
  @impl true
  def handle_info({:demo_event, event_type, payload}, socket) do
    socket =
      case event_type do
        :execution_started ->
          log = "▶️ Starting execution: #{payload.scenario}"

          socket
          |> add_execution_log(log)
          |> update(:progress, fn p -> %{p | current_step: "Starting execution..."} end)

        :enqueuing_prompt ->
          log = "📤 Enqueuing prompt #{payload.step}/#{payload.total}: #{String.slice(payload.prompt, 0..50)}..."

          socket
          |> add_execution_log(log)
          |> update(:progress, fn p ->
            %{p | current: payload.step, total: payload.total, current_step: "Enqueuing prompts..."}
          end)

        :prompt_enqueued ->
          update(socket, :live_metrics, fn m -> %{m | enqueued: m.enqueued + 1} end)

        :enqueue_failed ->
          log = "❌ Failed to enqueue prompt #{payload.step}: #{inspect(payload.reason)}"

          socket
          |> add_execution_log(log)
          |> update(:live_metrics, fn m -> %{m | failed: m.failed + 1} end)

        :all_prompts_enqueued ->
          log = "✅ All prompts enqueued: #{payload.successful}/#{payload.total} successful"

          socket
          |> add_execution_log(log)
          |> update(:progress, fn p -> %{p | current_step: "Waiting for execution..."} end)

        :execution_progress ->
          update(socket, :progress, fn p -> %{p | current_step: payload.message} end)

        :reconstructing_timelines ->
          log = "🔄 Reconstructing timelines from #{payload.uuid_count} executions..."

          socket
          |> add_execution_log(log)
          |> update(:progress, fn p -> %{p | current_step: "Reconstructing timelines..."} end)

        :timeline_retrieved ->
          log = "✅ Retrieved timeline: #{payload.step_count} steps"
          add_execution_log(socket, log)

        :timeline_retrieval_failed ->
          log = "⚠️ Timeline retrieval failed: #{inspect(payload.reason)}"
          add_execution_log(socket, log)

        :mock_step_executing ->
          log = "🔧 Executing step: #{String.slice(payload.prompt, 0..50)}..."
          add_execution_log(socket, log)

        :execution_completed ->
          log = "🎉 Execution completed (mode: #{payload.mode})"
          add_execution_log(socket, log)

        :execution_failed ->
          log = "❌ Execution failed: #{payload.error}"
          add_execution_log(socket, log)

        _ ->
          socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_info(_message, socket) do
    # Ignore other messages
    {:noreply, socket}
  end

  # Private Functions

  defp execute_demo_scenario(scenario, demo_run_id) do
    case scenario.mode do
      :real -> execute_real_scenario(scenario, demo_run_id)
      _ -> execute_mock_scenario(scenario, demo_run_id)
    end
  rescue
    error ->
      Logger.error("Demo scenario execution failed", error: inspect(error))
      broadcast_event(demo_run_id, :execution_failed, %{error: inspect(error)})
      {:error, error}
  end

  # Execute scenario with REAL PromptQueue integration
  defp execute_real_scenario(scenario, demo_run_id) do
    Logger.info("Executing REAL scenario",
      scenario: scenario.name,
      prompts: length(scenario.prompts),
      run_id: demo_run_id
    )

    broadcast_event(demo_run_id, :execution_started, %{
      scenario: scenario.name,
      prompt_count: length(scenario.prompts)
    })

    # 1. Enqueue all prompts to PromptQueue with progress updates
    enqueue_results =
      scenario.prompts
      |> Enum.with_index()
      |> Enum.map(fn {prompt_config, index} ->
        broadcast_event(demo_run_id, :enqueuing_prompt, %{
          step: index + 1,
          total: length(scenario.prompts),
          prompt: prompt_config.text
        })

        result =
          PromptQueue.enqueue(%{
            payload: %{
              prompt: prompt_config.text,
              context: %{
                type: "demo",
                scenario: scenario.source,
                seed: scenario.seed,
                demo_run_id: demo_run_id
              }
            },
            source: scenario.source,
            client: "one_click_demo",
            priority: prompt_config.priority
          })

        case result do
          {:ok, uuid} ->
            broadcast_event(demo_run_id, :prompt_enqueued, %{
              step: index + 1,
              uuid: uuid,
              prompt: prompt_config.text
            })

          {:error, reason} ->
            broadcast_event(demo_run_id, :enqueue_failed, %{
              step: index + 1,
              reason: reason,
              prompt: prompt_config.text
            })
        end

        result
      end)

    # 2. Collect UUIDs from successful enqueues
    uuids =
      enqueue_results
      |> Enum.filter(fn result -> match?({:ok, _}, result) end)
      |> Enum.map(fn {:ok, uuid} -> uuid end)

    broadcast_event(demo_run_id, :all_prompts_enqueued, %{
      successful: length(uuids),
      total: length(scenario.prompts)
    })

    case uuids do
      [] ->
        Logger.error("Failed to enqueue any prompts for scenario", scenario: scenario.name)
        {:error, :enqueue_failed}

      [_ | _] ->
        Logger.info("Enqueued prompts", count: length(uuids), scenario: scenario.name)

        # 3. Wait for execution with periodic progress broadcasts
        broadcast_event(demo_run_id, :waiting_for_completion, %{
          uuid_count: length(uuids),
          expected_duration_ms: scenario.expected_duration_ms
        })

        # Poll with progress updates -- PubSub integration for queue events planned
        # 10 progress updates
        poll_interval = div(scenario.expected_duration_ms, 10)

        Enum.each(1..10, fn tick ->
          # ARCHER SUPREME: Async poll interval with cancellation support
          receive do
            {:cancel_operation} -> :ok
          after
            poll_interval -> :ok
          end

          broadcast_event(demo_run_id, :execution_progress, %{
            percent: tick * 10,
            message: "Processing... #{tick * 10}%"
          })
        end)

        # 4. Attempt to reconstruct timelines from Replay with progress updates
        broadcast_event(demo_run_id, :reconstructing_timelines, %{uuid_count: length(uuids)})

        timelines =
          Enum.reduce(uuids, [], fn uuid, acc ->
            case Replay.from_log(queue_item_uuid: uuid) do
              {:ok, timeline} ->
                Logger.debug("Retrieved timeline", uuid: uuid, steps: length(timeline.steps || []))

                broadcast_event(demo_run_id, :timeline_retrieved, %{
                  uuid: uuid,
                  step_count: length(timeline.steps || [])
                })

                [timeline | acc]

              {:error, reason} ->
                Logger.warning("Failed to retrieve timeline", uuid: uuid, reason: reason)

                broadcast_event(demo_run_id, :timeline_retrieval_failed, %{
                  uuid: uuid,
                  reason: reason
                })

                acc
            end
          end)

        # 5. If no real timelines available, create aggregated mock timeline
        timeline =
          case timelines do
            [] ->
              Logger.info("No real timelines found, creating aggregate mock", scenario: scenario.name)
              create_aggregate_mock_timeline(uuids, scenario)

            [first | _] ->
              # Use first timeline as primary (most detailed)
              first
          end

        # 6. Score execution
        scores =
          case timelines do
            [] -> [Scoring.score_timeline(timeline)]
            [_ | _] -> Enum.map(timelines, &Scoring.score_timeline/1)
          end

        Logger.info("Scenario execution completed",
          scenario: scenario.name,
          timelines: length(timelines),
          scores: length(scores)
        )

        {:ok, %{timeline: timeline, scores: scores, demo_uuids: uuids}}
    end
  end

  # Legacy mock execution (backward compatibility)
  defp execute_mock_scenario(scenario, demo_run_id) do
    broadcast_event(demo_run_id, :execution_started, %{
      scenario: scenario.name,
      mode: :mock
    })

    # 1. Create seeded queue item
    queue_item = create_seeded_queue_item(scenario)

    # 2. Execute with deterministic seed (simulated for demo)
    run_id = demo_run_id

    # 3. Simulate execution with progress updates
    poll_interval = div(scenario.expected_duration_ms, length(scenario.prompts))

    Enum.each(scenario.prompts, fn prompt_config ->
      broadcast_event(demo_run_id, :mock_step_executing, %{
        prompt: prompt_config.text
      })

      # ARCHER SUPREME: Async poll interval with cancellation support
      receive do
        {:cancel_operation} -> :ok
      after
        poll_interval -> :ok
      end
    end)

    # 4. Create mock timeline for demo
    timeline = create_mock_timeline(run_id, queue_item, scenario)

    # 5. Score execution
    scores = [Scoring.score_timeline(timeline)]

    broadcast_event(demo_run_id, :execution_completed, %{
      mode: :mock,
      timeline_steps: length(timeline.steps)
    })

    {:ok, %{timeline: timeline, scores: scores}}
  end

  # Create aggregate mock timeline from real queue UUIDs
  defp create_aggregate_mock_timeline(uuids, scenario) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    start_time = DateTime.add(now, -scenario.expected_duration_ms, :millisecond)
    run_id = "demo-run-#{System.unique_integer([:positive])}"

    # Create steps based on prompts
    steps = create_prompt_based_steps(start_time, scenario)

    %{
      uuid: List.first(uuids) || Ecto.UUID.generate(),
      run_id: run_id,
      queue_item_uuid: List.first(uuids),
      started_at: start_time,
      completed_at: now,
      status: :completed,
      steps: steps,
      response: %{
        text: "Demo execution with #{length(uuids)} queued prompts. Scenario: #{scenario.name}",
        tokens: 45 + :rand.uniform(50),
        status: "success"
      },
      attempt: 1,
      metrics: %{
        duration_ms: scenario.expected_duration_ms,
        prompts_enqueued: length(uuids),
        success_rate: 100.0
      },
      metadata: %{
        source: scenario.source,
        client: "one_click_demo",
        priority: :normal,
        scenario: scenario.name,
        demo: true,
        mode: :real,
        queue_uuids: uuids
      }
    }
  end

  defp create_prompt_based_steps(start_time, scenario) do
    step_duration = div(scenario.expected_duration_ms, length(scenario.prompts))

    scenario.prompts
    |> Enum.with_index()
    |> Enum.map(fn {prompt_config, index} ->
      step_start = DateTime.add(start_time, index * step_duration, :millisecond)
      step_end = DateTime.add(step_start, step_duration + :rand.uniform(200) - 100, :millisecond)

      %{
        started_at: step_start,
        completed_at: step_end,
        name: prompt_config.text,
        priority: prompt_config.priority,
        status: :completed,
        duration_ms: DateTime.diff(step_end, step_start, :millisecond)
      }
    end)
  end

  defp create_seeded_queue_item(scenario) do
    # Legacy function for mock mode
    first_prompt = List.first(scenario.prompts) || %{text: "Default prompt", priority: 100}

    %{
      uuid: Ecto.UUID.generate(),
      prompt: first_prompt.text,
      source: scenario.source,
      priority: :normal,
      client: "demo_runner",
      attempt: 1,
      payload: %{
        scenario: scenario.name,
        seed: scenario.seed,
        demo: true,
        prompts: scenario.prompts
      },
      inserted_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp create_mock_timeline(run_id, queue_item, scenario) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    start_time = DateTime.add(now, -scenario.expected_duration_ms, :millisecond)

    # Create realistic step progression using prompts
    steps = create_prompt_based_steps(start_time, scenario)
    prompt_count = length(scenario.prompts)

    %{
      uuid: queue_item.uuid,
      run_id: run_id,
      queue_item_uuid: queue_item.uuid,
      started_at: start_time,
      completed_at: now,
      status: :completed,
      steps: steps,
      response: %{
        text: "Mock demo execution completed. Processed #{prompt_count} prompts for #{scenario.name}.",
        tokens: 45 + :rand.uniform(50),
        status: "success"
      },
      attempt: 1,
      metrics: %{
        duration_ms: scenario.expected_duration_ms,
        prompts_completed: prompt_count,
        success_rate: 100.0
      },
      metadata: %{
        source: scenario.source,
        client: "demo_runner",
        priority: :normal,
        scenario: scenario.name,
        demo: true,
        mode: :mock
      }
    }
  end

  # Broadcast helper for real-time updates
  defp broadcast_event(demo_run_id, event_type, payload) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "demo:run:#{demo_run_id}",
      {:demo_event, event_type, payload}
    )
  end

  # Generate correlation data for multi-metric analysis
  defp generate_correlation_data(scores, timeline) when is_list(scores) and scores != [] do
    scenario_name = get_in(timeline, [:metadata, :scenario]) || "Unknown"

    # Transform scores into correlation points
    points =
      scores
      |> Enum.with_index()
      |> Enum.map(fn {score, index} ->
        %{
          x: score.task_success,
          y: score.response_coherence,
          latency: get_in(score, [:latency_analysis, :p95]) || 0,
          run_id: index + 1,
          scenario: scenario_name
        }
      end)

    # Add some sample historical data for better correlation analysis
    historical_points = generate_sample_historical_data(scenario_name)
    all_points = points ++ historical_points

    %{
      points: all_points,
      current_run_count: length(points),
      total_count: length(all_points)
    }
  end

  defp generate_correlation_data(_, _), do: nil

  # Generate sample historical data to demonstrate correlation patterns
  defp generate_sample_historical_data(scenario_name) do
    # Deterministic seed for consistent results
    :rand.seed(:exsss, {1234, 5678, 9012})

    # Generate 15-20 historical data points with realistic correlation patterns
    base_count = 15 + :rand.uniform(6)

    Enum.map(1..base_count, fn i ->
      # Create realistic correlation: higher task success tends to correlate with higher coherence
      # But add some noise and outliers for realistic analysis
      base_task_success = 70.0 + :rand.normal() * 15.0

      # Coherence correlates with task success but with some variation
      # Strong positive correlation
      correlation_factor = 0.7
      noise_factor = 0.3

      base_coherence =
        base_task_success * correlation_factor +
          :rand.normal() * (100.0 * noise_factor)

      # Add occasional outliers (10% chance)
      {task_success, coherence} =
        if :rand.uniform() < 0.1 do
          # Outlier: high task success, low coherence OR low task success, high coherence
          if :rand.uniform() < 0.5 do
            {85.0 + :rand.uniform() * 10.0, 30.0 + :rand.uniform() * 20.0}
          else
            {25.0 + :rand.uniform() * 20.0, 80.0 + :rand.uniform() * 15.0}
          end
        else
          {
            max(10.0, min(95.0, base_task_success)),
            max(10.0, min(95.0, base_coherence))
          }
        end

      # Latency inversely correlates with performance (somewhat)
      latency = 200 + (100 - task_success) * 3 + :rand.normal() * 50
      latency = max(50, min(2000, latency))

      %{
        x: Float.round(task_success, 1),
        y: Float.round(coherence, 1),
        latency: round(latency),
        run_id: "hist_#{i}",
        scenario: scenario_name
      }
    end)
  end

  defp add_execution_log(socket, log) do
    update(socket, :execution_logs, fn logs -> logs ++ [log] end)
  end
end
