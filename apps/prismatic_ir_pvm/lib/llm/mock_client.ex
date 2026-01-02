defmodule LLM.MockClient do
  @moduledoc """
  Mock LLM client for testing IR generation.

  Returns pre-defined IR JSON responses for common workflows.
  Can be replaced with real LLM clients (Claude, GPT, etc.) in production.
  """

  @behaviour LLM.ClientBehaviour

  @doc """
  Generates mock IR JSON for testing.

  Extracts the workflow description from the prompt and matches keywords
  to return appropriate IR templates.
  """
  @impl true
  @spec generate(String.t(), keyword()) :: {:ok, String.t()} | {:error, String.t()}
  @doc """
  Executes generate.

    iex> LLM.MockClient.generate(arg_1, arg_1)
    result

    iex> LLM.MockClient.generate(arg_2, arg_2)
    result

    iex> LLM.MockClient.generate(arg_3, arg_3)
    result
  """
  def generate(prompt, _opts \\ []) do
    # Extract workflow description from prompt
    workflow = extract_workflow(prompt)

    cond do
      workflow =~ ~r/(email|Email)/i and not (workflow =~ ~r/person|Person/i) ->
        {:ok, email_lookup_ir()}

      workflow =~ ~r/(person|Person)/i ->
        {:ok, person_search_ir()}

      workflow =~ ~r/(OSINT|osint)/i ->
        {:ok, osint_investigation_ir()}

      true ->
        {:ok, simple_workflow_ir()}
    end
  end

  # Extract workflow description from full prompt
  defp extract_workflow(prompt) do
    case Regex.run(~r/Generate IR for the following workflow:\s*\n\s*\n(.+?)\n\s*\n/s, prompt) do
      [_, workflow] -> String.trim(workflow)
      nil -> prompt
    end
  end

  defp email_lookup_ir do
    """
    {
      "case_id": "llm-email-lookup",
      "version": "1.0.0",
      "pilot_scenario": "email_intelligence",
      "nodes": [
        {
          "id": "n1_fetch_email",
          "kind": "input",
          "name": "Fetch Email Input",
          "description": "Get email address from user",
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
          "description": "Gather intelligence about email",
          "op": "osint_email",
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
          "tags": ["osint"]
        },
        {
          "id": "n3_save_results",
          "kind": "side_effect",
          "name": "Save Results",
          "description": "Save intelligence results",
          "op": "save_report",
          "params": {"format": "json"},
          "inputs": [
            {"from": "n2_email_intelligence", "artifact": "email_intel", "type": "json"}
          ],
          "outputs": [
            {"artifact": "report_id", "type": "id"}
          ],
          "constraints": {
            "timeout_ms": 10000,
            "max_retries": 2,
            "required": true
          },
          "guards": [],
          "tags": ["storage"]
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
          "to": "n3_save_results",
          "artifacts": ["email_intel"],
          "kind": "data"
        }
      ],
      "outputs": [
        {"from": "n3_save_results", "artifact": "report_id"}
      ]
    }
    """
  end

  defp person_search_ir do
    """
    {
      "case_id": "llm-person-search",
      "version": "1.0.0",
      "pilot_scenario": "person_intelligence",
      "nodes": [
        {
          "id": "n1_input",
          "kind": "input",
          "name": "Get Person Info",
          "description": "Retrieve person identifiers",
          "op": "fetch_person_input",
          "params": {},
          "inputs": [],
          "outputs": [
            {"artifact": "person_name", "type": "text"}
          ],
          "constraints": {
            "timeout_ms": 5000,
            "max_retries": 1,
            "required": true
          },
          "guards": [],
          "tags": []
        },
        {
          "id": "n2_social_media",
          "kind": "transform",
          "name": "Social Media Search",
          "description": "Search social media platforms",
          "op": "search_social_media",
          "params": {"platforms": ["linkedin", "twitter"]},
          "inputs": [
            {"from": "n1_input", "artifact": "person_name", "type": "text"}
          ],
          "outputs": [
            {"artifact": "social_profiles", "type": "json"}
          ],
          "constraints": {
            "timeout_ms": 30000,
            "max_retries": 2,
            "required": false
          },
          "guards": [],
          "tags": ["parallel"]
        },
        {
          "id": "n3_public_records",
          "kind": "transform",
          "name": "Public Records Search",
          "description": "Search public records databases",
          "op": "search_public_records",
          "params": {"databases": ["business_registry"]},
          "inputs": [
            {"from": "n1_input", "artifact": "person_name", "type": "text"}
          ],
          "outputs": [
            {"artifact": "public_records", "type": "json"}
          ],
          "constraints": {
            "timeout_ms": 30000,
            "max_retries": 2,
            "required": false
          },
          "guards": [],
          "tags": ["parallel"]
        },
        {
          "id": "n4_aggregate",
          "kind": "aggregate",
          "name": "Combine Results",
          "description": "Merge all search results",
          "op": "merge_results",
          "params": {},
          "inputs": [
            {"from": "n2_social_media", "artifact": "social_profiles", "type": "json"},
            {"from": "n3_public_records", "artifact": "public_records", "type": "json"}
          ],
          "outputs": [
            {"artifact": "combined_intel", "type": "json"}
          ],
          "constraints": {
            "timeout_ms": 10000,
            "max_retries": 1,
            "required": true
          },
          "guards": [],
          "tags": []
        }
      ],
      "edges": [
        {
          "from": "n1_input",
          "to": "n2_social_media",
          "artifacts": ["person_name"],
          "kind": "data"
        },
        {
          "from": "n1_input",
          "to": "n3_public_records",
          "artifacts": ["person_name"],
          "kind": "data"
        },
        {
          "from": "n2_social_media",
          "to": "n4_aggregate",
          "artifacts": ["social_profiles"],
          "kind": "data"
        },
        {
          "from": "n3_public_records",
          "to": "n4_aggregate",
          "artifacts": ["public_records"],
          "kind": "data"
        }
      ],
      "outputs": [
        {"from": "n4_aggregate", "artifact": "combined_intel"}
      ]
    }
    """
  end

  defp osint_investigation_ir do
    """
    {
      "case_id": "llm-osint-investigation",
      "version": "1.0.0",
      "pilot_scenario": "osint_full_investigation",
      "nodes": [
        {
          "id": "n1_fetch_target",
          "kind": "input",
          "name": "Fetch Target",
          "description": "Get investigation target identifier",
          "op": "fetch_target_input",
          "params": {},
          "inputs": [],
          "outputs": [
            {"artifact": "target_id", "type": "text"}
          ],
          "constraints": {
            "timeout_ms": 5000,
            "max_retries": 1,
            "required": true
          },
          "guards": [],
          "tags": []
        },
        {
          "id": "n2_email_osint",
          "kind": "transform",
          "name": "Email OSINT",
          "description": "Email intelligence gathering",
          "op": "osint_email_full",
          "params": {},
          "inputs": [
            {"from": "n1_fetch_target", "artifact": "target_id", "type": "text"}
          ],
          "outputs": [
            {"artifact": "email_data", "type": "json"}
          ],
          "constraints": {
            "timeout_ms": 40000,
            "max_retries": 2,
            "required": true
          },
          "guards": [],
          "tags": ["osint"]
        },
        {
          "id": "n3_web_osint",
          "kind": "transform",
          "name": "Web OSINT",
          "description": "Web presence analysis",
          "op": "osint_web_search",
          "params": {},
          "inputs": [
            {"from": "n1_fetch_target", "artifact": "target_id", "type": "text"}
          ],
          "outputs": [
            {"artifact": "web_data", "type": "json"}
          ],
          "constraints": {
            "timeout_ms": 40000,
            "max_retries": 2,
            "required": false
          },
          "guards": [],
          "tags": ["osint"]
        },
        {
          "id": "n4_risk_analysis",
          "kind": "transform",
          "name": "Risk Analysis",
          "description": "Analyze risk indicators",
          "op": "analyze_risk",
          "params": {},
          "inputs": [
            {"from": "n2_email_osint", "artifact": "email_data", "type": "json"},
            {"from": "n3_web_osint", "artifact": "web_data", "type": "json"}
          ],
          "outputs": [
            {"artifact": "risk_score", "type": "json"}
          ],
          "constraints": {
            "timeout_ms": 20000,
            "max_retries": 1,
            "required": true
          },
          "guards": [],
          "tags": []
        },
        {
          "id": "n5_generate_report",
          "kind": "side_effect",
          "name": "Generate Report",
          "description": "Create investigation report",
          "op": "generate_report",
          "params": {"format": "pdf"},
          "inputs": [
            {"from": "n4_risk_analysis", "artifact": "risk_score", "type": "json"}
          ],
          "outputs": [
            {"artifact": "report_id", "type": "id"}
          ],
          "constraints": {
            "timeout_ms": 15000,
            "max_retries": 2,
            "required": true
          },
          "guards": [],
          "tags": []
        }
      ],
      "edges": [
        {
          "from": "n1_fetch_target",
          "to": "n2_email_osint",
          "artifacts": ["target_id"],
          "kind": "data"
        },
        {
          "from": "n1_fetch_target",
          "to": "n3_web_osint",
          "artifacts": ["target_id"],
          "kind": "data"
        },
        {
          "from": "n2_email_osint",
          "to": "n4_risk_analysis",
          "artifacts": ["email_data"],
          "kind": "data"
        },
        {
          "from": "n3_web_osint",
          "to": "n4_risk_analysis",
          "artifacts": ["web_data"],
          "kind": "data"
        },
        {
          "from": "n4_risk_analysis",
          "to": "n5_generate_report",
          "artifacts": ["risk_score"],
          "kind": "data"
        }
      ],
      "outputs": [
        {"from": "n5_generate_report", "artifact": "report_id"}
      ]
    }
    """
  end

  defp simple_workflow_ir do
    """
    {
      "case_id": "llm-simple-workflow",
      "version": "1.0.0",
      "pilot_scenario": "simple_data_processing",
      "nodes": [
        {
          "id": "n1_input",
          "kind": "input",
          "name": "Fetch Input",
          "description": "Get input data",
          "op": "fetch_input",
          "params": {},
          "inputs": [],
          "outputs": [
            {"artifact": "input_data", "type": "json"}
          ],
          "constraints": {
            "timeout_ms": 10000,
            "max_retries": 1,
            "required": true
          },
          "guards": [],
          "tags": []
        },
        {
          "id": "n2_process",
          "kind": "transform",
          "name": "Process Data",
          "description": "Transform input data",
          "op": "process_data",
          "params": {},
          "inputs": [
            {"from": "n1_input", "artifact": "input_data", "type": "json"}
          ],
          "outputs": [
            {"artifact": "output_data", "type": "json"}
          ],
          "constraints": {
            "timeout_ms": 20000,
            "max_retries": 2,
            "required": true
          },
          "guards": [],
          "tags": []
        }
      ],
      "edges": [
        {
          "from": "n1_input",
          "to": "n2_process",
          "artifacts": ["input_data"],
          "kind": "data"
        }
      ],
      "outputs": [
        {"from": "n2_process", "artifact": "output_data"}
      ]
    }
    """
  end
end
