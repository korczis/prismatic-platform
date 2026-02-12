defmodule PrismaticTrinityNexus.AIPipeline do
  @moduledoc """
  Streaming AI analysis pipeline for real-time intelligence processing.

  Provides:
  - Multi-model AI analysis (Claude, GPT-4, Ollama)
  - Real-time streaming analysis as OSINT data arrives
  - Progressive insight building and correlation detection
  - Confidence scoring and evidence weighting
  - Cost optimization and rate limiting
  """

  use GenServer
  require Logger

  alias PrismaticTrinityNexus.{Investigation, AIPipeline}

  @doc """
  Starts AI analysis pipeline for an investigation.
  """
  @spec start_analysis(Investigation.t()) :: :ok | {:error, term()}
  def start_analysis(%Investigation{} = investigation) do
    GenServer.call(__MODULE__, {:start_analysis, investigation})
  end

  @doc """
  Stops AI analysis pipeline for an investigation.
  """
  @spec stop_analysis(Investigation.t()) :: :ok
  def stop_analysis(%Investigation{} = investigation) do
    GenServer.call(__MODULE__, {:stop_analysis, investigation})
  end

  @doc """
  Gets current analysis status for an investigation.
  """
  @spec get_analysis_status(String.t()) :: [AIPipeline.AnalysisStatus.t()]
  def get_analysis_status(investigation_id) do
    GenServer.call(__MODULE__, {:get_analysis_status, investigation_id})
  end

  @doc """
  Processes new OSINT data through the AI pipeline.
  """
  @spec process_osint_data(String.t(), String.t(), map()) :: :ok
  def process_osint_data(investigation_id, source_name, data) do
    GenServer.cast(__MODULE__, {:process_osint_data, investigation_id, source_name, data})
  end

  @doc """
  Subscribes to real-time AI insights for an investigation.
  """
  @spec subscribe_insights(String.t()) :: :ok
  def subscribe_insights(investigation_id) do
    Phoenix.PubSub.subscribe(
      PrismaticTrinityNexus.PubSub,
      "ai_insights:#{investigation_id}"
    )
  end

  # GenServer Implementation

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    state = %{
      active_investigations: %{},
      analysis_queue: :queue.new(),
      processing: %{},
      model_clients: initialize_model_clients()
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:start_analysis, investigation}, _from, state) do
    case start_investigation_analysis(investigation, state) do
      {:ok, new_state} -> {:reply, :ok, new_state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:stop_analysis, investigation}, _from, state) do
    new_state = stop_investigation_analysis(investigation, state)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:get_analysis_status, investigation_id}, _from, state) do
    status = get_investigation_analysis_status(investigation_id, state)
    {:reply, status, state}
  end

  @impl true
  def handle_cast({:process_osint_data, investigation_id, source_name, data}, state) do
    new_state = queue_analysis(investigation_id, source_name, data, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:process_queue, state) do
    new_state = process_analysis_queue(state)
    schedule_queue_processing()
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:analysis_complete, analysis_id, result}, state) do
    new_state = handle_analysis_complete(analysis_id, result, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:analysis_failed, analysis_id, error}, state) do
    new_state = handle_analysis_failed(analysis_id, error, state)
    {:noreply, new_state}
  end

  # Private implementation functions

  @spec start_investigation_analysis(Investigation.t(), map()) ::
          {:ok, map()} | {:error, term()}
  defp start_investigation_analysis(investigation, state) do
    investigation_id = investigation.id

    if Map.has_key?(state.active_investigations, investigation_id) do
      {:error, :already_active}
    else
      # Subscribe to OSINT results for this investigation
      Phoenix.PubSub.subscribe(
        PrismaticTrinityNexus.PubSub,
        "osint_results:#{investigation_id}"
      )

      # Initialize analysis tracking
      analysis_state = %{
        investigation: investigation,
        analyses: [],
        insights: [],
        correlations: [],
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      new_state = %{
        state
        | active_investigations:
            Map.put(state.active_investigations, investigation_id, analysis_state)
      }

      # Start queue processing if not already running
      schedule_queue_processing()

      {:ok, new_state}
    end
  end

  defp stop_investigation_analysis(investigation, state) do
    investigation_id = investigation.id

    # Unsubscribe from OSINT results
    Phoenix.PubSub.unsubscribe(
      PrismaticTrinityNexus.PubSub,
      "osint_results:#{investigation_id}"
    )

    # Remove from active investigations
    %{
      state |
      active_investigations: Map.delete(state.active_investigations, investigation_id)
    }
  end

  defp get_investigation_analysis_status(investigation_id, state) do
    case Map.get(state.active_investigations, investigation_id) do
      nil -> []
      analysis_state -> analysis_state.analyses
    end
  end

  defp queue_analysis(investigation_id, source_name, data, state) do
    analysis_task = %{
      id: generate_analysis_id(),
      investigation_id: investigation_id,
      source_name: source_name,
      data: data,
      type: detect_analysis_type(source_name, data),
      priority: calculate_priority(source_name, data),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_queue = :queue.in(analysis_task, state.analysis_queue)
    %{state | analysis_queue: new_queue}
  end

  defp process_analysis_queue(state) do
    case :queue.out(state.analysis_queue) do
      {{:value, task}, new_queue} ->
        # Start processing this task
        new_state = start_analysis_task(task, %{state | analysis_queue: new_queue})
        # Process more if queue isn't empty
        if not :queue.is_empty(new_queue) do
          process_analysis_queue(new_state)
        else
          new_state
        end

      {:empty, _queue} ->
        state
    end
  end

  defp start_analysis_task(task, state) do
    # Select appropriate model based on task type and investigation config
    model = select_model_for_task(task, state)

    # Create analysis status
    analysis_status = %AIPipeline.AnalysisStatus{
      id: task.id,
      investigation_id: task.investigation_id,
      model: model,
      analysis_type: task.type,
      status: :processing,
      created_at: task.created_at,
      processing_started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Start async analysis
    Task.start(fn ->
      perform_analysis(task, model, analysis_status)
    end)

    # Add to processing tracking
    new_processing = Map.put(state.processing, task.id, analysis_status)
    %{state | processing: new_processing}
  end

  defp perform_analysis(task, model, analysis_status) do
    try do
      # Generate analysis prompt based on task type and data
      prompt = generate_analysis_prompt(task)

      # Execute AI analysis
      result = case model do
        :claude_sonnet -> query_claude(prompt, model: "claude-3-5-sonnet-20241022")
        :claude_opus -> query_claude(prompt, model: "claude-3-opus-20240229")
        :gpt4 -> query_openai(prompt, model: "gpt-4")
        :gpt4_turbo -> query_openai(prompt, model: "gpt-4-turbo")
        :ollama -> query_ollama(prompt)
      end

      # Parse and structure the result
      structured_result = structure_analysis_result(result, task, analysis_status)

      # Report success
      send(__MODULE__, {:analysis_complete, task.id, structured_result})

    rescue
      error ->
        Logger.error("AI analysis failed for #{task.id}: #{inspect(error)}")
        send(__MODULE__, {:analysis_failed, task.id, error})
    end
  end

  defp handle_analysis_complete(analysis_id, result, state) do
    # Remove from processing
    new_processing = Map.delete(state.processing, analysis_id)

    # Broadcast insight
    broadcast_insight(result)

    # Update investigation state with new insight
    investigation_id = result.investigation_id
    case Map.get(state.active_investigations, investigation_id) do
      nil ->
        %{state | processing: new_processing}

      investigation_state ->
        new_insights = [result | investigation_state.insights]
        updated_investigation_state = %{investigation_state | insights: new_insights}

        new_active = Map.put(state.active_investigations, investigation_id, updated_investigation_state)
        %{state | active_investigations: new_active, processing: new_processing}
    end
  end

  defp handle_analysis_failed(analysis_id, error, state) do
    Logger.error("Analysis #{analysis_id} failed: #{inspect(error)}")
    new_processing = Map.delete(state.processing, analysis_id)
    %{state | processing: new_processing}
  end

  defp initialize_model_clients do
    %{
      claude: %{available: true, rate_limit: %{requests_per_minute: 50}},
      openai: %{available: true, rate_limit: %{requests_per_minute: 60}},
      ollama: %{available: true, rate_limit: %{requests_per_minute: 1000}}
    }
  end

  defp select_model_for_task(task, _state) do
    case task.type do
      :osint_correlation -> :claude_opus  # Best for complex reasoning
      :risk_assessment -> :claude_sonnet  # Good balance of speed/quality
      :data_extraction -> :gpt4_turbo     # Excellent for structured extraction
      :timeline_analysis -> :claude_sonnet
      _ -> :claude_sonnet  # Default
    end
  end

  defp detect_analysis_type(source_name, _data) do
    case source_name do
      "whois" -> :technical_analysis
      "dns_records" -> :technical_analysis
      "haveibeenpwned" -> :risk_assessment
      "ares_cz" -> :business_analysis
      _ -> :general_analysis
    end
  end

  defp calculate_priority(source_name, _data) do
    case source_name do
      "haveibeenpwned" -> :high  # Security-critical
      "ares_cz" -> :high        # Legal/compliance critical
      _ -> :normal
    end
  end

  defp generate_analysis_prompt(task) do
    base_context = """
    You are an expert intelligence analyst processing OSINT data for investigation ID: #{task.investigation_id}.

    Source: #{task.source_name}
    Data Type: #{task.type}

    Raw Data:
    #{Jason.encode!(task.data, pretty: true)}

    Please provide:
    1. Key insights and findings
    2. Risk assessment (scale 1-10)
    3. Potential correlations with other data sources
    4. Recommended follow-up actions
    5. Confidence score for your analysis

    Format your response as structured JSON with these fields:
    {
      "insights": ["insight1", "insight2", ...],
      "risk_score": number,
      "correlations": [{"type": "...", "description": "...", "confidence": 0.0-1.0}],
      "follow_up": ["action1", "action2", ...],
      "confidence": 0.0-1.0,
      "summary": "brief summary"
    }
    """

    base_context
  end

  defp query_claude(_prompt, _opts) do
    # Mock implementation - would integrate with actual Claude API
    %{
      "insights" => ["Technical infrastructure analysis completed"],
      "risk_score" => 3,
      "correlations" => [],
      "follow_up" => ["Verify domain ownership"],
      "confidence" => 0.85,
      "summary" => "Standard domain configuration detected"
    }
  end

  defp query_openai(_prompt, _opts) do
    # Mock implementation - would integrate with actual OpenAI API
    %{
      "insights" => ["Data extraction completed"],
      "risk_score" => 2,
      "correlations" => [],
      "follow_up" => ["Cross-reference with other sources"],
      "confidence" => 0.80,
      "summary" => "Structured data extracted successfully"
    }
  end

  defp query_ollama(_prompt) do
    # Mock implementation - would integrate with local Ollama
    %{
      "insights" => ["Local analysis completed"],
      "risk_score" => 1,
      "correlations" => [],
      "follow_up" => ["Continue monitoring"],
      "confidence" => 0.75,
      "summary" => "Basic analysis completed locally"
    }
  end

  defp structure_analysis_result(ai_result, task, analysis_status) do
    %{
      id: analysis_status.id,
      investigation_id: task.investigation_id,
      source_name: task.source_name,
      model: analysis_status.model,
      analysis_type: task.type,
      insights: ai_result["insights"] || [],
      risk_score: ai_result["risk_score"] || 0,
      correlations: ai_result["correlations"] || [],
      follow_up: ai_result["follow_up"] || [],
      confidence: ai_result["confidence"] || 0.0,
      summary: ai_result["summary"] || "",
      processed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        processing_time_ms: calculate_processing_time(analysis_status.processing_started_at)
      }
    }
  end

  defp broadcast_insight(result) do
    investigation_id = result.investigation_id

    # Broadcast to AI insights channel
    Phoenix.PubSub.broadcast(
      PrismaticTrinityNexus.PubSub,
      "ai_insights:#{investigation_id}",
      {:ai_insight, result}
    )

    # Broadcast to investigation channel
    Phoenix.PubSub.broadcast(
      PrismaticTrinityNexus.PubSub,
      "investigation:#{investigation_id}",
      {:investigation_update, investigation_id, :ai_insight, result}
    )
  end

  defp generate_analysis_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end

  defp calculate_processing_time(started_at) do
    DateTime.diff(DateTime.utc_now(), started_at, :millisecond)
  end

  defp schedule_queue_processing do
    Process.send_after(__MODULE__, :process_queue, 100)
  end
end