defmodule AIAD.PlanFromConversation do
  @moduledoc """
  Converts conversation history to structured AIAD Execution Plans.

  Integrates with Prismatic.LLM to analyze conversation context and generate
  validated execution plans with strict JSON schema adherence.
  """

  alias AIAD.ExecutionPlan
  alias Prismatic.LLM.RuntimeAdapter
  require Logger

  @doc """
  Generate an execution plan from conversation history.

  ## Parameters

  - `conversation_history` - List of conversation messages or text string
  - `options` - Optional configuration
    - `:project` - Project name for context (default: "unknown")
    - `:provider` - LLM provider (:openai, :anthropic, etc.)
    - `:max_retries` - Maximum validation retries (default: 3)

  ## Returns

  - `{:ok, %ExecutionPlan{}}` - Successfully generated and validated plan
  - `{:error, reason}` - Generation or validation failed

  ## Examples

      iex> AIAD.PlanFromConversation.generate([
      ...>   %{role: "user", content: "Add a new user registration endpoint"},
      ...>   %{role: "assistant", content: "I'll create that endpoint for you"}
      ...> ])
      {:ok, %AIAD.ExecutionPlan{...}}

      iex> AIAD.PlanFromConversation.generate("Add user login API", project: "myapp")
      {:ok, %AIAD.ExecutionPlan{...}}
  """
  def generate(conversation_history, opts \\ []) do
    with {:ok, analysis} <- analyze_conversation(conversation_history, opts),
         {:ok, plan_data} <- generate_plan_data(analysis, opts),
         {:ok, plan} <- ExecutionPlan.new(plan_data),
         :ok <- ExecutionPlan.validate(plan) do
      Logger.info("[AIAD] Generated execution plan: #{plan.meta.plan_id}")
      {:ok, plan}
    else
      {:error, reason} = error ->
        Logger.error("[AIAD] Plan generation failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Generate execution plan with retry logic for validation failures.

  Retries up to max_retries times if LLM produces invalid JSON or structure.
  """
  def generate_with_retry(conversation_history, opts \\ []) do
    max_retries = Keyword.get(opts, :max_retries, 3)
    do_generate_with_retry(conversation_history, opts, max_retries, [])
  end

  # Private functions

  defp do_generate_with_retry(conversation_history, opts, retries_left, previous_errors)
       when retries_left > 0 do
    case generate(conversation_history, opts) do
      {:ok, plan} ->
        if previous_errors != [] do
          Logger.info("[AIAD] Plan generation succeeded after #{length(previous_errors)} retries")
        end

        {:ok, plan}

      {:error, reason} ->
        Logger.warning(
          "[AIAD] Plan generation failed (#{retries_left} retries left): #{inspect(reason)}"
        )

        do_generate_with_retry(conversation_history, opts, retries_left - 1, [
          reason | previous_errors
        ])
    end
  end

  defp do_generate_with_retry(_conversation_history, _opts, 0, errors) do
    Logger.error("[AIAD] Plan generation failed after all retries: #{inspect(errors)}")
    {:error, {:max_retries_exceeded, errors}}
  end

  defp analyze_conversation(conversation_history, opts) do
    project = Keyword.get(opts, :project, "unknown")

    prompt = build_analysis_prompt(conversation_history, project)

    # Generate session_id for tracking - AIAD system operations
    session_id = Keyword.get(opts, :session_id, "aiad_plan_#{System.unique_integer([:positive])}")
    tenant_id = Keyword.get(opts, :tenant_id, "aiad_system")

    runtime_opts = [
      tenant_id: tenant_id,
      session_id: session_id,
      provider: Keyword.get(opts, :provider, :openai),
      model: get_model_for_analysis(opts),
      prompt: prompt,
      # Low temperature for structured output
      temperature: 0.1,
      tags: %{operation: "plan_analysis", project: project}
    ]

    case RuntimeAdapter.send_request(runtime_opts) do
      {:ok, %{content: response}} ->
        parse_conversation_analysis(response)

      {:ok, response} when is_binary(response) ->
        parse_conversation_analysis(response)

      {:ok, response} when is_map(response) ->
        parse_conversation_analysis(Map.get(response, :content, inspect(response)))

      error ->
        error
    end
  end

  defp generate_plan_data(analysis, opts) do
    project = Keyword.get(opts, :project, "unknown")

    prompt = build_plan_generation_prompt(analysis, project)

    # Generate session_id for tracking - AIAD system operations
    session_id = Keyword.get(opts, :session_id, "aiad_plan_#{System.unique_integer([:positive])}")
    tenant_id = Keyword.get(opts, :tenant_id, "aiad_system")

    runtime_opts = [
      tenant_id: tenant_id,
      session_id: session_id,
      provider: Keyword.get(opts, :provider, :openai),
      model: get_model_for_generation(opts),
      prompt: prompt,
      # Zero temperature for strict JSON adherence
      temperature: 0.0,
      tags: %{operation: "plan_generation", project: project}
    ]

    case RuntimeAdapter.send_request(runtime_opts) do
      {:ok, %{content: response}} ->
        parse_plan_json(response)

      {:ok, response} when is_binary(response) ->
        parse_plan_json(response)

      {:ok, response} when is_map(response) ->
        parse_plan_json(Map.get(response, :content, inspect(response)))

      error ->
        error
    end
  end

  defp build_analysis_prompt(conversation_history, project) do
    messages = format_conversation(conversation_history)

    """
    Analyze the following conversation to extract development intent and requirements.

    PROJECT: #{project}

    CONVERSATION:
    #{messages}

    Extract and identify:
    1. Primary intent (what needs to be built/changed)
    2. Target components/files mentioned
    3. Functionality requirements
    4. Testing requirements mentioned
    5. Risk factors or concerns
    6. Success criteria mentioned

    Respond with a structured analysis in this format:

    INTENT: [primary development intent in 1-2 sentences]
    COMPONENTS: [list of components/files/areas mentioned]
    FUNCTIONALITY: [specific functionality requirements]
    TESTING: [testing requirements if mentioned]
    RISKS: [potential risks or concerns]
    SUCCESS: [success criteria if mentioned]
    TYPE: [code_change|infra_change|doc_update|config_change]
    """
  end

  defp build_plan_generation_prompt(analysis, project) do
    """
    Generate a complete AIAD Execution Plan based on this analysis.

    PROJECT: #{project}
    ANALYSIS:
    #{analysis}

    Generate a valid JSON execution plan following this EXACT schema:

    {
      "meta": {
        "plan_id": "plan-[random-id]",
        "source": "conversation",
        "created_at": "[ISO8601 timestamp]",
        "created_by": "aiad"
      },
      "context": {
        "project": "#{project}",
        "apps": ["app1", "app2"],
        "domains": ["domain1", "domain2"]
      },
      "intents": [
        {
          "type": "code_change|infra_change|doc_update|config_change",
          "description": "Clear description of what to implement",
          "target_files": ["path/to/file1.ex", "path/to/file2.ex"],
          "implementation_details": {
            "key": "value"
          }
        }
      ],
      "tests": [
        {
          "type": "unit|integration|property|e2e",
          "description": "Test description",
          "test_file": "test/path/test_file.exs",
          "test_cases": ["test_case_name"],
          "coverage_requirements": {"min_coverage": 90}
        }
      ],
      "acceptance_criteria": [
        {
          "priority": "must|should|could",
          "description": "Success criteria",
          "verification_method": "automated|manual",
          "success_criteria": {"status_code": 200}
        }
      ],
      "risk_flags": [
        {
          "severity": "low|medium|high",
          "description": "Risk description",
          "mitigation": "How to mitigate",
          "impact_areas": ["api", "database"]
        }
      ],
      "execution_hints": {
        "branch_base": "main",
        "target_branch": "feature/description",
        "allow_migrations": false,
        "max_files_touched": 10,
        "max_diff_size": 1000
      }
    }

    CRITICAL REQUIREMENTS:
    1. Return ONLY valid JSON - no explanations, no markdown, no extra text
    2. All string values must be non-empty
    3. All enum values must match exactly (case-sensitive)
    4. Include at least one intent and one acceptance criteria
    5. Generate realistic file paths based on the project structure

    JSON RESPONSE:
    """
  end

  defp format_conversation(conversation_history) when is_list(conversation_history) do
    conversation_history
    |> Enum.map(&format_message/1)
    |> Enum.join("\n\n")
  end

  defp format_conversation(conversation_history) when is_binary(conversation_history) do
    conversation_history
  end

  defp format_message(%{role: role, content: content}) do
    "#{String.upcase(role)}: #{content}"
  end

  defp format_message(%{"role" => role, "content" => content}) do
    "#{String.upcase(role)}: #{content}"
  end

  defp format_message(message) when is_binary(message) do
    "USER: #{message}"
  end

  defp parse_conversation_analysis(response) do
    # Simple parsing - in production might want more sophisticated parsing
    {:ok, response}
  end

  defp parse_plan_json(response) do
    # Extract JSON from response (handle cases where LLM adds extra text)
    json_text = extract_json(response)

    case Jason.decode(json_text) do
      {:ok, data} ->
        {:ok, data}

      {:error, reason} ->
        Logger.error("[AIAD] JSON decode failed: #{inspect(reason)}")
        {:error, {:json_decode_error, reason}}
    end
  end

  defp extract_json(text) do
    # Find JSON block in response
    case Regex.run(~r/\{.*\}/s, text) do
      [json] ->
        json

      nil ->
        # If no JSON block found, assume entire response is JSON
        String.trim(text)
    end
  end

  defp get_model_for_analysis(opts) do
    Keyword.get(opts, :analysis_model, "gpt-4")
  end

  defp get_model_for_generation(opts) do
    Keyword.get(opts, :generation_model, "gpt-4")
  end
end
