defmodule Prismatic.OSINT.Enrichment.DocumentBuilder do
  @moduledoc """
  Builds final markdown documents from agent outputs.

  Combines results from all agents into a comprehensive, well-structured OSINT source document.
  """

  require Logger

  @doc """
  Builds a complete document from agent outputs.

  ## Parameters

    * `metadata` - Source metadata (country, category, etc.)
    * `coordinator_output` - Planning and coordination data
    * `researcher_output` - Research findings
    * `technical_output` - Technical documentation and code
    * `legal_output` - Legal and compliance information
    * `usecase_output` - Practical use cases

  ## Returns

    * `{:ok, markdown_content}` - Successfully built document
    * `{:error, reason}` - Failed to build document
  """
  @spec build(map(), map(), map(), map(), map(), map()) :: {:ok, String.t()} | {:error, term()}
  def build(metadata, coordinator, researcher, technical, legal, usecase) do
    try do
      sections = [
        build_frontmatter(metadata),
        build_title(metadata),
        build_overview(researcher),
        build_access_information(researcher),
        build_data_structure(researcher),
        build_integration_guide(technical),
        build_use_cases(usecase),
        build_legal_compliance(legal),
        build_technical_notes(technical),
        build_examples(technical, usecase),
        build_references(researcher),
        build_metadata_footer(metadata, coordinator)
      ]

      document =
        sections
        |> Enum.reject(&is_nil/1)
        |> Enum.join("\n\n")

      {:ok, document}
    rescue
      e ->
        Logger.error("Failed to build document: #{inspect(e)}")
        {:error, {:build_error, e}}
    end
  end

  # Private Functions - Section Builders

  defp build_frontmatter(metadata) do
    """
    ---
    title: #{metadata.source_name}
    country: #{metadata.country}
    category: #{metadata.category}
    subcategory: #{metadata.subcategory}
    last_updated: #{Date.utc_today()}
    ---
    """
  end

  defp build_title(metadata) do
    """
    # #{metadata.source_name} - #{metadata.country_name} OSINT Source

    **Category**: #{metadata.category_name}
    **Subcategory**: #{metadata.subcategory_name}
    **Jurisdiction**: #{metadata.country_name}
    """
  end

  defp build_overview(researcher) do
    """
    ## Overview

    #{get_in(researcher, ["official_info", "description"]) || ""}

    - **Official Name**: #{get_in(researcher, ["official_info", "name"]) || "Unknown"}
    - **Operator**: #{get_in(researcher, ["official_info", "operator"]) || "Unknown"}
    - **Official Website**: #{get_in(researcher, ["official_info", "website"]) || "N/A"}
    - **Established**: #{get_in(researcher, ["official_info", "established"]) || "N/A"}
    - **Status**: #{get_in(researcher, ["official_info", "status"]) || "Active"}
    - **Reliability**: #{get_in(researcher, ["official_info", "reliability"]) || "Medium"}
    """
  end

  defp build_access_information(researcher) do
    access = get_in(researcher, ["access_info"]) || %{}

    """
    ## Access Information

    ### Primary Access
    - **URL**: #{Map.get(access, "url", "N/A")}
    - **Access Level**: #{Map.get(access, "access_level", "Unknown")}
    - **Authentication**: #{Map.get(access, "authentication", "Unknown")}
    - **Cost**: #{Map.get(access, "cost", "Unknown")}

    ### API Information
    #{if Map.get(access, "has_api"),
      do: """
      - **API Endpoint**: #{Map.get(access, "api_endpoint", "N/A")}
      - **API Documentation**: #{Map.get(access, "api_docs", "N/A")}
      - **Rate Limits**: #{Map.get(access, "rate_limits", "Unknown")}
      """,
      else: "No API available"}

    ### Language Support
    #{(Map.get(access, "languages", []) || []) |> Enum.join(", ")}
    """
  end

  defp build_data_structure(researcher) do
    data_types = get_in(researcher, ["data_types"]) || []

    """
    ## Data Structure

    #{Enum.map_join(data_types, "\n", fn dt ->
      """
      ### #{Map.get(dt, "type", "Unknown Type")}

      **Available Fields**: #{(Map.get(dt, "fields", []) || []) |> Enum.join(", ")}
      **Format**: #{Map.get(dt, "format", "Unknown")}
      **Update Frequency**: #{Map.get(dt, "update_frequency", "Unknown")}
      """
    end)}
    """
  end

  defp build_integration_guide(technical) do
    """
    ## Integration Guide

    ### Direct HTTP Access

    ```elixir
    #{get_in(technical, ["code_examples", "http_client"]) || "# No example available"}
    ```

    ### API Integration

    ```elixir
    #{get_in(technical, ["code_examples", "api_client"]) || "# No API integration example"}
    ```

    ### Rate Limiting Best Practices

    #{get_in(technical, ["rate_limiting_guide"]) || "Implement appropriate rate limiting based on source requirements."}
    """
  end

  defp build_use_cases(usecase) do
    cases = get_in(usecase, ["use_cases"]) || []

    """
    ## Practical Use Cases

    #{Enum.map_join(cases, "\n\n", fn uc ->
      """
      ### #{Map.get(uc, "title", "Use Case")}

      **Scenario**: #{Map.get(uc, "scenario", "")}

      **Query Example**:
      ```
      #{Map.get(uc, "query_example", "")}
      ```

      **Expected Results**: #{Map.get(uc, "expected_results", "")}
      """
    end)}
    """
  end

  defp build_legal_compliance(legal) do
    """
    ## Legal & Compliance

    ### Data Protection
    #{get_in(legal, ["data_protection", "summary"]) || "Standard GDPR compliance applies."}

    ### Terms of Service
    #{get_in(legal, ["terms_of_service"]) || "Review official terms of service before use."}

    ### Data Usage Rights
    - #{(get_in(legal, ["data_usage_rights"]) || []) |> Enum.join("\n- ")}

    ### Privacy Considerations
    #{get_in(legal, ["privacy_considerations"]) || "Handle personal data according to applicable regulations."}

    ### Attribution Requirements
    #{get_in(legal, ["attribution"]) || "No specific attribution required."}
    """
  end

  defp build_technical_notes(technical) do
    """
    ## Technical Notes

    ### Known Issues
    #{(get_in(technical, ["known_issues"]) || []) |> Enum.map_join("\n", &"- #{&1}")}

    ### Integration Complexity
    **Level**: #{get_in(technical, ["integration_complexity"]) || "Medium"}

    ### Performance Considerations
    #{get_in(technical, ["performance_notes"]) || "Standard performance expectations."}
    """
  end

  defp build_examples(technical, usecase) do
    """
    ## Examples

    #{Enum.map_join(get_in(usecase, ["examples"]) || [], "\n\n", fn example ->
      """
      ### Example: #{Map.get(example, "title", "Untitled")}

      #{Map.get(example, "description", "")}

      ```elixir
      #{Map.get(example, "code", "")}
      ```

      **Output**:
      ```
      #{Map.get(example, "output", "")}
      ```
      """
    end)}
    """
  end

  defp build_references(researcher) do
    """
    ## References

    - **Official Documentation**: #{get_in(researcher, ["official_info", "documentation"]) || "N/A"}
    - **Community Resources**: #{get_in(researcher, ["community_resources"]) || "N/A"}
    - **Related Sources**: #{(get_in(researcher, ["related_sources"]) || []) |> Enum.join(", ")}
    """
  end

  defp build_metadata_footer(_metadata, coordinator) do
    """
    ---

    **Last Updated**: #{Date.utc_today()}
    **Maintained By**: Prismatic OSINT Intelligence
    **Quality Score**: #{get_in(coordinator, ["assessment", "estimated_quality_score"]) || "N/A"}/10
    **Enrichment Status**: Complete

    *This document was automatically enriched by the Prismatic OSINT Enrichment System.*
    """
  end
end
