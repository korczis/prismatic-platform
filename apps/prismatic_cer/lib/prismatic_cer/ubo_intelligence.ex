defmodule PrismaticCer.UboIntelligence do
  @moduledoc """
  UBO Intelligence for akciová společnost and complex ownership structures.

  Provides intelligence-based UBO deduction when direct ownership data is unavailable,
  particularly for joint-stock companies (akciová společnost) where shareholders
  may not be publicly disclosed.

  Uses data from:
  - Hlídač státu (public contracts, subsidies, political connections)
  - Justice.cz (board members, statutory representatives)
  - Cross-ownership patterns
  - Contract signatory analysis

  ## Whether Hlídač státu was consulted (GitLab #2120)

  Every answer carries `hlidac_statu_consulted`: `true` for an akciová společnost, whose
  analysis queries Hlídač státu (`hlidac_statu_intelligence.available` then says whether it
  answered), `false` for every other legal form, whose answer is built without querying it.
  `PrismaticCer.Vetting` reads the flag: not consulted is left out of `sources_checked`,
  consulted without an answer is listed in `sources_not_checked`.

  `HlidacStatu.get_company_profile/1` answers a company that `/firmy/<ico>` does not know
  (HTTP 404) with a stand-in profile (`company: nil`) whose `criminal_records` say "no
  records" although the criminal-records dataset was never searched. For such a profile the
  dataset is searched here (`hlidac_intelligence/2`); when that search fails, Hlídač státu
  did not answer (`available: false`), so the "criminal conviction" condition is never read
  from a search that did not run (GitLab #2120).
  """

  alias PrismaticOsintSources.Adapters.Czech.HlidacStatu

  require Logger

  @doc """
  Analyzes UBO intelligence for companies with complex ownership structures.

  Returns enhanced UBO data with intelligence-based deductions and recommendations.
  """
  @spec analyze_ubo_intelligence(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def analyze_ubo_intelligence(ico, company_info) do
    legal_form = get_legal_form(company_info)

    case legal_form do
      "akciová společnost" ->
        analyze_akciova_spolecnost(ico, company_info)

      "Akciová společnost" ->
        analyze_akciova_spolecnost(ico, company_info)

      _ ->
        {:ok,
         %{
           intelligence_available: false,
           hlidac_statu_consulted: false,
           legal_form: legal_form,
           requires_intelligence: false,
           recommendation: "Standard UBO verification sufficient"
         }}
    end
  end

  # Private functions

  # `legal_form` arrives in two shapes, both real:
  #   * ARES (PrismaticOsintSources.Adapters.Czech.Ares) returns a map,
  #     %{code: "121", name: "akciová společnost"}
  #   * CommercialRegister — the fallback used when ARES has no record — returns
  #     a plain string; `commercial_register_result.ex` declares it as :string.
  #
  # The previous implementation started with `get_in([:legal_form, :name])`,
  # which raises FunctionClauseError in Access.get/3 the moment `legal_form` is
  # a binary. The `|| Map.get(...)` fallback below it was written for exactly
  # that case but could never be reached, so every vetting that fell back to
  # CommercialRegister crashed in gather_vetting_data/3.
  defp get_legal_form(company_info) do
    case Map.get(company_info, :legal_form) do
      %{name: name} when is_binary(name) -> name
      name when is_binary(name) -> name
      _ -> "unknown"
    end
  end

  defp analyze_akciova_spolecnost(ico, company_info) do
    Logger.info("Analyzing akciová společnost UBO intelligence for ICO #{ico}")

    # Get Hlídač státu intelligence
    hlidac_intel =
      ico
      |> HlidacStatu.get_company_profile()
      |> hlidac_intelligence(fn -> HlidacStatu.get_criminal_records(ico) end)

    case hlidac_intel do
      %{available: false, error: reason} ->
        Logger.warning("Hlídač státu data unavailable for #{ico}: #{inspect(reason)}")

      _available ->
        :ok
    end

    # Build intelligence report
    {:ok,
     %{
       intelligence_available: true,
       hlidac_statu_consulted: true,
       legal_form: "akciová společnost",
       requires_recursive_vetting: true,
       limitation: "Direct UBO identification not possible for joint-stock companies",
       hlidac_statu_intelligence: hlidac_intel,
       criminal_records: Map.get(hlidac_intel, :criminal_records),
       recommendations: build_recommendations(hlidac_intel, company_info),
       confidence_level: calculate_confidence(hlidac_intel),
       next_steps: [
         "Recursively vet parent companies to identify ultimate natural persons",
         "Request direct UBO disclosure from company",
         "Cross-reference with board member registry from justice.cz",
         "Analyze contract signatories for controlling persons"
       ]
     }}
  end

  @doc false
  # The Hlídač státu intelligence for a `HlidacStatu.get_company_profile/1` answer. A stand-in
  # profile (`company: nil`, the company is unknown to `/firmy/`) was built without searching
  # the criminal-records dataset, so `criminal_records_fun` searches it: its records make the
  # intelligence available, its error makes it unavailable (GitLab #2120). Public for offline
  # tests.
  @spec hlidac_intelligence({:ok, map()} | {:error, term()}, (-> {:ok, map()} | {:error, term()})) ::
          map()
  def hlidac_intelligence({:ok, %{company: nil} = profile}, criminal_records_fun) do
    case criminal_records_fun.() do
      {:ok, records} when is_map(records) ->
        profile |> Map.put(:criminal_records, records) |> available_intelligence()

      {:error, reason} ->
        unavailable_intelligence({:criminal_records_unavailable, reason})

      other ->
        unavailable_intelligence({:criminal_records_unavailable, {:unexpected_answer, other}})
    end
  end

  def hlidac_intelligence({:ok, profile}, _criminal_records_fun) when is_map(profile),
    do: available_intelligence(profile)

  def hlidac_intelligence({:error, reason}, _criminal_records_fun),
    do: unavailable_intelligence(reason)

  defp available_intelligence(profile) do
    contracts = Map.get(profile, :contracts, %{})

    %{
      available: true,
      contracts_count: Map.get(contracts, :total, 0),
      subsidies_count: profile |> Map.get(:subsidies, %{}) |> Map.get(:total, 0),
      political_connections: length(Map.get(profile, :political_connections, [])),
      criminal_records: Map.get(profile, :criminal_records, %{has_records: false, records: []}),
      risk_assessment: Map.get(profile, :risk_assessment, %{}),
      top_contract_partners: extract_top_partners(contracts)
    }
  end

  defp unavailable_intelligence(reason) do
    %{available: false, error: reason, criminal_records: %{has_records: false, records: []}}
  end

  defp extract_top_partners(contracts) when is_map(contracts) do
    results = Map.get(contracts, :results, [])

    results
    |> Enum.flat_map(fn contract ->
      recipients = Map.get(contract, "prijemce", [])
      List.wrap(recipients)
    end)
    |> Enum.filter(fn partner ->
      ico = Map.get(partner, "ico")
      ico && ico != ""
    end)
    |> Enum.frequencies_by(&Map.get(&1, "ico"))
    |> Enum.sort_by(fn {_ico, count} -> -count end)
    |> Enum.take(5)
    |> Enum.map(fn {ico, count} ->
      partner =
        results
        |> Enum.flat_map(&List.wrap(Map.get(&1, "prijemce", [])))
        |> Enum.find(&(Map.get(&1, "ico") == ico))

      %{
        ico: ico,
        name: Map.get(partner, "nazev", "Unknown"),
        contract_count: count
      }
    end)
  end

  defp extract_top_partners(_), do: []

  defp build_recommendations(hlidac_intel, _company_info) when is_map(hlidac_intel) do
    recommendations = []

    # MANDATORY: Always request direct disclosure for akciová společnost
    # Per user requirement: "sometimes we cannot decide find UBO from public records so we should add reccomendation to ask the company"
    recommendations = [
      "⚠️ MANDATORY: Request direct UBO disclosure from company as required by Czech AML regulations (§7 AML Act)",
      "Obtain certified ownership structure document (výpis z obchodního rejstříku with shareholders)",
      "Verify board composition and controlling persons from justice.cz"
      | recommendations
    ]

    # Check for Hlídač státu data availability
    if Map.get(hlidac_intel, :available, false) do
      # Check for high public contract activity
      contracts_count = Map.get(hlidac_intel, :contracts_count, 0)

      recommendations =
        if contracts_count > 100 do
          [
            "High public contract activity (#{contracts_count} contracts) - enhanced due diligence recommended"
            | recommendations
          ]
        else
          recommendations
        end

      # Check for political connections
      political = Map.get(hlidac_intel, :political_connections, 0)

      recommendations =
        if political > 0 do
          [
            "Political connections detected (#{political}) - higher scrutiny required"
            | recommendations
          ]
        else
          recommendations
        end

      # Check for subsidies
      subsidies = Map.get(hlidac_intel, :subsidies_count, 0)

      recommendations =
        if subsidies > 5 do
          [
            "Significant subsidy recipient (#{subsidies} subsidies) - verify use of public funds"
            | recommendations
          ]
        else
          recommendations
        end

      # Add corporate shareholder specific recommendations
      recommendations =
        recommendations ++
          [
            "🏢 DETECTED: Corporate shareholders only (no natural person UBOs identified)",
            "📋 REQUIRED: Traverse ownership chain to identify ultimate natural persons",
            "🔍 INVESTIGATE: Corporate shareholders must disclose their own beneficial owners"
          ]

      Enum.reverse(recommendations)
    else
      # When Hlídač státu data unavailable
      recommendations ++
        [
          "Public records cannot provide definitive UBO information",
          "🏢 LIMITATION: Corporate shareholders detected - ultimate natural persons not accessible",
          "Consider additional OSINT sources if available",
          "Document inability to verify UBO through public sources in compliance file"
        ]
    end
  end

  defp build_recommendations(_, _) do
    [
      "⚠️ MANDATORY: Request direct UBO disclosure from company as required by Czech AML regulations (§7 AML Act)",
      "Public records unavailable - direct company disclosure required",
      "Document inability to verify UBO through public sources in compliance file"
    ]
  end

  defp calculate_confidence(hlidac_intel) when is_map(hlidac_intel) do
    if Map.get(hlidac_intel, :available, false) do
      contracts = Map.get(hlidac_intel, :contracts_count, 0)

      cond do
        contracts > 100 -> :medium
        contracts > 10 -> :low
        true -> :very_low
      end
    else
      :very_low
    end
  end

  defp calculate_confidence(_), do: :very_low
end
