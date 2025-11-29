defmodule PrismaticCrawler.Examples.LLMExtractionExample do
  @moduledoc """
  Example usage of LLM-enhanced extraction for Czech business intelligence.

  This module demonstrates how to use the LLM integration layer for
  intelligent web scraping of Czech registries.

  ## Prerequisites

  1. Configure Anthropic API key:
     ```bash
     export ANTHROPIC_API_KEY="***REMOVED***"
     ```

  2. Ensure LLM providers are configured in config.exs

  ## Basic Usage

      alias PrismaticCrawler.Examples.LLMExtractionExample

      # Extract company data from ARES
      {:ok, result} = LLMExtractionExample.extract_ares_company("12345678")

      # Extract from Custom HTML
      html = "<html>...</html>"
      {:ok, result} = LLMExtractionExample.extract_custom(html)

  ## Advanced Usage

      # Batch extraction
      icos = ["12345678", "87654321", "11111111"]
      {:ok, results} = LLMExtractionExample.batch_extract_ares(icos)

      # With validation and storage
      {:ok, result} = LLMExtractionExample.extract_with_validation("12345678")
  """

  require Logger

  alias PrismaticCrawler.{ExtractionJob, LLMExtractor, LLMValidator}

  @doc """
  Extract company data from Czech ARES registry using LLM.

  ## Parameters

  - `ico` - Czech company ID (IČO)
  - `opts` - Options:
    - `:mode` - Extraction mode (default: :hybrid)
    - `:validate` - Enable validation (default: true)
    - `:store` - Store results (default: false)

  ## Examples

      iex> LLMExtractionExample.extract_ares_company("12345678")
      {:ok, %{
        data: %{
          company_name: "ACME Corp s.r.o.",
          ico: "12345678",
          address: "Praha 1, Václavské náměstí 1",
          legal_form: "s.r.o.",
          status: "active"
        },
        extraction: %{method: :hybrid, confidence: 0.92},
        validation: %{completeness: 1.0, consistency: 0.95}
      }}
  """
  def extract_ares_company(ico, opts \\ []) do
    mode = Keyword.get(opts, :mode, :hybrid)
    validate = Keyword.get(opts, :validate, true)
    store = Keyword.get(opts, :store, false)

    # Define extraction schema for Czech company data
    schema = %{
      company_name: "Extract the full company name (obchodní firma)",
      ico: "Extract the company registration number (IČO) - should be 8 digits",
      dic: "Extract the tax ID (DIČ) if present",
      address: "Extract the full registered address (sídlo)",
      legal_form: "Extract the legal form (právní forma) - e.g., s.r.o., a.s.",
      registration_date: "Extract the registration date (datum vzniku)",
      status: "Extract the company status (stav) - active/inactive",
      business_activity: "Extract the main business activity (předmět podnikání)",
      statutory_body: "Extract the statutory body/director (statutární orgán)"
    }

    # CSS fallback rules for hybrid mode
    css_rules = %{
      company_name: ".company-name, .firma",
      ico: ".ico, .identification-number",
      dic: ".dic, .tax-id",
      address: ".address, .sidlo",
      legal_form: ".legal-form, .pravni-forma",
      status: ".status, .stav"
    }

    # Build ARES URL
    url = "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/#{ico}"

    # Create extraction job
    job = %ExtractionJob{
      url: url,
      schema: schema,
      css_rules: css_rules,
      extraction_mode: mode,
      validate: validate,
      store: store,
      storage_key: "ares:#{ico}",
      metadata: %{
        source: "ares",
        registry_type: "business",
        country: "CZ",
        extracted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    # Execute extraction
    case ExtractionJob.execute(job) do
      {:ok, result} ->
        Logger.info("Successfully extracted ARES data for IČO: #{ico}")
        {:ok, result}

      {:error, reason} = error ->
        Logger.error("Failed to extract ARES data for IČO #{ico}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Extract data from custom HTML content.

  ## Parameters

  - `html` - HTML content to extract from
  - `schema` - Extraction schema (map of field -> instruction)
  - `opts` - Options:
    - `:mode` - Extraction mode (default: :semantic)
    - `:css_rules` - CSS fallback rules (default: %{})

  ## Examples

      iex> html = "<div class='company'><h1>ACME</h1></div>"
      iex> schema = %{company_name: "Extract company name"}
      iex> LLMExtractionExample.extract_custom(html, schema)
      {:ok, %{data: %{company_name: "ACME"}, ...}}
  """
  def extract_custom(html, schema, opts \\ []) do
    mode = Keyword.get(opts, :mode, :semantic)
    css_rules = Keyword.get(opts, :css_rules, %{})

    LLMExtractor.extract_with_llm(html, schema, mode: mode, css_rules: css_rules)
  end

  @doc """
  Batch extract multiple companies from ARES.

  ## Parameters

  - `icos` - List of Czech company IDs
  - `opts` - Options passed to extract_ares_company/2

  ## Examples

      iex> icos = ["12345678", "87654321"]
      iex> LLMExtractionExample.batch_extract_ares(icos)
      {:ok, [%{data: %{...}}, %{data: %{...}}]}
  """
  def batch_extract_ares(icos, opts \\ []) when is_list(icos) do
    max_concurrency = Keyword.get(opts, :max_concurrency, 5)

    Logger.info("Starting batch extraction for #{length(icos)} companies")

    results =
      icos
      |> Enum.map(fn ico ->
        %ExtractionJob{
          url: "https://ares.gov.cz/ekonomicke-subjekty-v-be/rest/ekonomicke-subjekty/#{ico}",
          schema: ares_schema(),
          css_rules: ares_css_rules(),
          extraction_mode: Keyword.get(opts, :mode, :hybrid),
          validate: Keyword.get(opts, :validate, true),
          store: Keyword.get(opts, :store, false),
          storage_key: "ares:#{ico}"
        }
      end)
      |> ExtractionJob.execute_batch(max_concurrency: max_concurrency, timeout: 60_000)

    case results do
      {:ok, batch_results} ->
        successful = Enum.count(batch_results, &match?({:ok, _}, &1))

        Logger.info(
          "Batch extraction complete: #{successful}/#{length(icos)} successful"
        )

        {:ok, batch_results}

      error ->
        error
    end
  end

  @doc """
  Extract and validate data with comprehensive quality checks.

  ## Parameters

  - `ico` - Czech company ID
  - `opts` - Options

  ## Examples

      iex> LLMExtractionExample.extract_with_validation("12345678")
      {:ok, %{
        data: %{...},
        validation: %{
          completeness: 1.0,
          consistency: 0.95,
          anomalies: []
        }
      }}
  """
  def extract_with_validation(ico, opts \\ []) do
    # First, extract data
    case extract_ares_company(ico, Keyword.put(opts, :validate, false)) do
      {:ok, extraction_result} ->
        # Then, perform comprehensive validation
        schema = ares_schema()

        case LLMValidator.validate_and_enrich(
               extraction_result.data,
               schema,
               enable_enrichment: true,
               required_fields: [:company_name, :ico, :address]
             ) do
          {:ok, validation_result} ->
            # Merge results
            complete_result = %{
              data: validation_result.validated_data,
              extraction: extraction_result.extraction,
              validation: validation_result.validation_report,
              field_confidence: validation_result.field_confidence,
              performance: extraction_result.performance
            }

            Logger.info(
              "Validation complete for IČO #{ico}: " <>
                "Completeness #{validation_result.validation_report.completeness}, " <>
                "Consistency #{validation_result.validation_report.consistency}"
            )

            {:ok, complete_result}

          {:error, reason} = error ->
            Logger.error("Validation failed for IČO #{ico}: #{inspect(reason)}")
            error
        end

      {:error, reason} = error ->
        Logger.error("Extraction failed for IČO #{ico}: #{inspect(reason)}")
        error
    end
  end

  # Private helper functions

  defp ares_schema do
    %{
      company_name: "Extract the full company name (obchodní firma)",
      ico: "Extract the company registration number (IČO) - should be 8 digits",
      dic: "Extract the tax ID (DIČ) if present",
      address: "Extract the full registered address (sídlo)",
      legal_form: "Extract the legal form (právní forma) - e.g., s.r.o., a.s.",
      registration_date: "Extract the registration date (datum vzniku)",
      status: "Extract the company status (stav) - active/inactive",
      business_activity: "Extract the main business activity (předmět podnikání)",
      statutory_body: "Extract the statutory body/director (statutární orgán)"
    }
  end

  defp ares_css_rules do
    %{
      company_name: ".company-name, .firma",
      ico: ".ico, .identification-number",
      dic: ".dic, .tax-id",
      address: ".address, .sidlo",
      legal_form: ".legal-form, .pravni-forma",
      status: ".status, .stav"
    }
  end
end
