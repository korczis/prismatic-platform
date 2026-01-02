defmodule LLM.Prompts do
  @moduledoc """
  LLM prompt templates for IR generation.

  This module contains system prompts, few-shot examples, and templates
  for generating IR (Intermediate Representation) from natural language
  workflow descriptions.

  ## Prompt Strategy

  1. **System Prompt**: Explains IR structure, node types, and rules
  2. **Few-Shot Examples**: 2-3 complete examples of workflows → IR
  3. **Validation Feedback**: Error messages for refinement
  4. **Output Format**: Strict JSON format for easy parsing

  ## Example Usage

      prompt = LLM.Prompts.generate_ir_prompt(
        "Find information about an email address using OSINT tools"
      )
      
      # Send to LLM, get response, parse IR
  """

  @doc """
  Generates complete prompt for IR generation from workflow description.
  """
  @spec generate_ir_prompt(String.t(), keyword()) :: String.t()
  @doc """
  Executes generate ir prompt.

    iex> LLM.Prompts.generate_ir_prompt(arg_1, arg_1)
    result

    iex> LLM.Prompts.generate_ir_prompt(arg_2, arg_2)
    result

    iex> LLM.Prompts.generate_ir_prompt(arg_3, arg_3)
    result
  """
  def generate_ir_prompt(workflow_description, opts \\ []) do
    include_examples = Keyword.get(opts, :include_examples, true)
    validation_errors = Keyword.get(opts, :validation_errors, [])

    parts = [
      system_prompt(),
      if(include_examples, do: few_shot_examples(), else: nil),
      if(validation_errors != [], do: validation_feedback(validation_errors), else: nil),
      user_prompt(workflow_description)
    ]

    parts
    |> Enum.reject(&is_nil/1)
    |> Enum.join("\n\n")
  end

  @doc """
  System prompt explaining IR structure and generation rules.
  """
  def system_prompt do
    """
    # IR (Intermediate Representation) Generation Task

    You are an expert at converting workflow descriptions into structured Intermediate Representation (IR) for execution.

    ## IR Structure

    An IR Case consists of:
    - **case_id**: Unique identifier
    - **version**: Always "1.0.0"
    - **pilot_scenario**: Descriptive name
    - **nodes**: Array of workflow nodes
    - **edges**: Array of dependencies between nodes
    - **outputs**: Array of output references

    ## Node Types

    1. **input** - Fetch data from external source
       - op: operation name (e.g., "fetch_email_data")
       - params: operation parameters
       - outputs: artifacts produced

    2. **transform** - Process data through function/agent
       - op: operation name (e.g., "analyze_email")
       - params: operation parameters
       - inputs: artifacts consumed
       - outputs: artifacts produced

    3. **aggregate** - Combine multiple inputs
       - op: operation name (e.g., "synthesize_results")
       - params: operation parameters
       - inputs: multiple artifacts
       - outputs: combined artifact

    4. **side_effect** - Persist data or trigger action
       - op: operation name (e.g., "save_report")
       - params: operation parameters
       - inputs: artifacts consumed
       - outputs: optional result artifacts

    5. **decision** - Conditional branching
       - op: operation name
       - params: condition parameters
       - guards: conditional rules

    ## Node Structure

    ```json
    {
      "id": "unique_node_id",
      "kind": "input|transform|aggregate|side_effect|decision",
      "name": "Human-readable name",
      "description": "What this node does",
      "op": "operation_name",
      "params": {},
      "inputs": [
        {"from": "source_node_id", "artifact": "artifact_name", "type": "json|text|number|id"}
      ],
      "outputs": [
        {"artifact": "artifact_name", "type": "json|text|number|id"}
      ],
      "constraints": {
        "timeout_ms": 30000,
        "max_retries": 2,
        "required": true
      },
      "guards": [],
      "tags": []
    }
    ```

    ## Edge Structure

    ```json
    {
      "from": "source_node_id",
      "to": "destination_node_id",
      "artifacts": ["artifact1", "artifact2"],
      "kind": "data"
    }
    ```

    ## Output Structure

    ```json
    {
      "from": "node_id",
      "artifact": "artifact_name"
    }
    ```

    ## Rules

    1. All node IDs must be unique
    2. All edges must reference existing nodes
    3. All input artifacts must be produced by upstream nodes
    4. All output artifacts must be produced by some node
    5. Graph must be acyclic (no circular dependencies)
    6. Use descriptive names and IDs (e.g., "n1_fetch_email", not "node1")
    7. Specify artifact types accurately (json, text, number, id, score)
    8. Set reasonable timeouts (5-60 seconds for most operations)

    ## Output Format

    Return ONLY valid JSON matching the IR Case structure. Do not include markdown code blocks or explanations.
    """
  end

  @doc """
  Few-shot examples of workflow → IR conversion.
  """
  def few_shot_examples do
    """
    # Examples

    ## Example 1: Simple Email Lookup

    **Workflow**: "Look up an email address and return basic information"

    **IR**:
    ```json
    {
      "case_id": "email-lookup-simple",
      "version": "1.0.0",
      "pilot_scenario": "email_lookup",
      "nodes": [
        {
          "id": "n1_fetch_email",
          "kind": "input",
          "name": "Fetch Email Data",
          "description": "Retrieve email address from input",
          "op": "fetch_email_input",
          "params": {},
          "inputs": [],
          "outputs": [
            {"artifact": "email_address", "type": "text"}
          ],
          "constraints": {
            "timeout_ms": 5000,
            "max_retries": 1,
            "required": true
          },
          "guards": [],
          "tags": ["input"]
        },
        {
          "id": "n2_email_intelligence",
          "kind": "transform",
          "name": "Email Intelligence",
          "description": "Gather intelligence about email address",
          "op": "osint_email_lookup",
          "params": {"sources": ["breaches", "reputation"]},
          "inputs": [
            {"from": "n1_fetch_email", "artifact": "email_address", "type": "text"}
          ],
          "outputs": [
            {"artifact": "email_intel", "type": "json"}
          ],
          "constraints": {
            "timeout_ms": 30000,
            "max_retries": 2,
            "required": true
          },
          "guards": [],
          "tags": ["osint", "email"]
        },
        {
          "id": "n3_format_results",
          "kind": "transform",
          "name": "Format Results",
          "description": "Format intelligence results for output",
          "op": "format_json",
          "params": {"format": "summary"},
          "inputs": [
            {"from": "n2_email_intelligence", "artifact": "email_intel", "type": "json"}
          ],
          "outputs": [
            {"artifact": "formatted_results", "type": "json"}
          ],
          "constraints": {
            "timeout_ms": 5000,
            "max_retries": 1,
            "required": true
          },
          "guards": [],
          "tags": ["formatting"]
        }
      ],
      "edges": [
        {
          "from": "n1_fetch_email",
          "to": "n2_email_intelligence",
          "artifacts": ["email_address"],
          "kind": "data"
        },
        {
          "from": "n2_email_intelligence",
          "to": "n3_format_results",
          "artifacts": ["email_intel"],
          "kind": "data"
        }
      ],
      "outputs": [
        {"from": "n3_format_results", "artifact": "formatted_results"}
      ]
    }
    ```

    ## Example 2: Parallel Data Gathering

    **Workflow**: "Search for a person across multiple databases and combine results"

    **IR**:
    ```json
    {
      "case_id": "person-multi-search",
      "version": "1.0.0",
      "pilot_scenario": "person_search",
      "nodes": [
        {
          "id": "n1_input",
          "kind": "input",
          "name": "Get Person Info",
          "description": "Retrieve person name and identifiers",
          "op": "fetch_person_input",
          "params": {},
          "inputs": [],
          "outputs": [
            {"artifact": "person_name", "type": "text"},
            {"artifact": "person_id", "type": "id"}
          ],
          "constraints": {"timeout_ms": 5000, "max_retries": 1, "required": true},
          "guards": [],
          "tags": []
        },
        {
          "id": "n2_search_db1",
          "kind": "transform",
          "name": "Search Database 1",
          "description": "Search first database",
          "op": "search_database",
          "params": {"database": "db1"},
          "inputs": [
            {"from": "n1_input", "artifact": "person_name", "type": "text"}
          ],
          "outputs": [
            {"artifact": "db1_results", "type": "json"}
          ],
          "constraints": {"timeout_ms": 20000, "max_retries": 2, "required": false},
          "guards": [],
          "tags": ["parallel"]
        },
        {
          "id": "n3_search_db2",
          "kind": "transform",
          "name": "Search Database 2",
          "description": "Search second database",
          "op": "search_database",
          "params": {"database": "db2"},
          "inputs": [
            {"from": "n1_input", "artifact": "person_name", "type": "text"}
          ],
          "outputs": [
            {"artifact": "db2_results", "type": "json"}
          ],
          "constraints": {"timeout_ms": 20000, "max_retries": 2, "required": false},
          "guards": [],
          "tags": ["parallel"]
        },
        {
          "id": "n4_combine",
          "kind": "aggregate",
          "name": "Combine Results",
          "description": "Merge results from all databases",
          "op": "merge_results",
          "params": {},
          "inputs": [
            {"from": "n2_search_db1", "artifact": "db1_results", "type": "json"},
            {"from": "n3_search_db2", "artifact": "db2_results", "type": "json"}
          ],
          "outputs": [
            {"artifact": "combined_results", "type": "json"}
          ],
          "constraints": {"timeout_ms": 10000, "max_retries": 1, "required": true},
          "guards": [],
          "tags": []
        }
      ],
      "edges": [
        {"from": "n1_input", "to": "n2_search_db1", "artifacts": ["person_name"], "kind": "data"},
        {"from": "n1_input", "to": "n3_search_db2", "artifacts": ["person_name"], "kind": "data"},
        {"from": "n2_search_db1", "to": "n4_combine", "artifacts": ["db1_results"], "kind": "data"},
        {"from": "n3_search_db2", "to": "n4_combine", "artifacts": ["db2_results"], "kind": "data"}
      ],
      "outputs": [
        {"from": "n4_combine", "artifact": "combined_results"}
      ]
    }
    ```
    """
  end

  @doc """
  User prompt template with workflow description.
  """
  @spec user_prompt(String.t()) :: term()
  @doc """
  Executes user prompt.

    iex> LLM.Prompts.user_prompt(arg_1)
    result

    iex> LLM.Prompts.user_prompt(arg_2)
    result

    iex> LLM.Prompts.user_prompt(arg_3)
    result
  """
  def user_prompt(workflow_description) do
    """
    # Task

    Generate IR for the following workflow:

    #{workflow_description}

    Return ONLY the JSON IR structure, no explanations or markdown.
    """
  end

  @doc """
  Validation feedback template for refinement iterations.
  """
  @spec validation_feedback(list()) :: boolean()
  @doc """
  Executes validation feedback.

    iex> LLM.Prompts.validation_feedback(arg_1)
    result

    iex> LLM.Prompts.validation_feedback(arg_2)
    result

    iex> LLM.Prompts.validation_feedback(arg_3)
    result
  """
  def validation_feedback(errors) when is_list(errors) do
    error_list = Enum.map_join(errors, "\n", fn error -> "- #{error}" end)

    """
    # Validation Errors

    The previous IR output had the following errors:

    #{error_list}

    Please fix these errors and regenerate the IR.
    """
  end

  @doc """
  Generates refinement prompt with validation errors.
  """
  @spec refinement_prompt(String.t(), [String.t()]) :: String.t()
  @doc """
  Executes refinement prompt.

    iex> LLM.Prompts.refinement_prompt(arg_1, "id_1")
    result

    iex> LLM.Prompts.refinement_prompt(arg_2, "id_2")
    result

    iex> LLM.Prompts.refinement_prompt(arg_3, "id_3")
    result
  """
  def refinement_prompt(original_workflow, validation_errors) do
    """
    # IR Refinement Task

    The IR you generated for this workflow had validation errors.

    ## Original Workflow

    #{original_workflow}

    ## Validation Errors

    #{Enum.map_join(validation_errors, "\n", fn error -> "- #{error}" end)}

    ## Instructions

    Fix the errors above and regenerate the complete IR JSON. Focus on:
    1. Ensuring all referenced nodes exist
    2. Making sure artifacts flow correctly
    3. Avoiding circular dependencies
    4. Using proper node kinds (input, transform, aggregate, side_effect, decision)

    Return ONLY the corrected JSON IR structure.
    """
  end
end
