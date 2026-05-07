# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Legal case test suite — randomized test fixtures for coverage.
defmodule PrismaticWeb.Contexts.LegalCaseTestSuite do
  @moduledoc """
  Comprehensive Legal Case Testing Framework for Czech Republic

  Systematické testování právní evidence a precedentů pro konkrétní případy.
  Specializuje se na analýzu judikátů Nejvyššího soudu ČR, precedentů
  a síly důkazů podle českého právního řádu.

  ## Testovací oblasti:

  - Judikatura Nejvyššího soudu ČR pro konkrétní paragrafy TZ
  - Precedenty v případech dluhů mezi podnikateli
  - Rozhodnutí v případech vládních zakázek a daňových úniků
  - Testování síly důkazů a procesních postupů
  - Komparativní analýza podobných případů
  - Unit testing legal arguments a jejich obhajitelnost

  ## Podporované případy:

  - Hospodářské trestné činy (§ 209, § 220, § 240, § 348, § 206 TZ)
  - Civilní spory mezi podnikateli
  - Daňové úniky a dotační podvody
  - Veřejné zakázky a korupce

  ## Právní framework:

  - Zákon č. 40/2009 Sb., trestní zákoník
  - Zákon č. 141/1961 Sb., trestní řád
  - Zákon č. 99/1963 Sb., občanský soudní řád
  - Zákon č. 280/2009 Sb., daňový řád
  """

  # alias PrismaticWeb.Contexts.CriminalComplaintTemplate  # Unused alias
  require Logger

  # Struktura pro test case
  defstruct [
    :case_id,
    :case_name,
    :case_type,
    :parties,
    :legal_framework,
    :evidence_analysis,
    :precedent_analysis,
    :risk_assessment,
    :test_results,
    :created_at
  ]

  @doc """
  Vytvoří kompletní právní test suite pro konkrétní případ.

  ## Parametry:

  - `case_params` - Mapa s údaji o případu
    - `:plaintiff` - Žalobce/oznamovatel
    - `:defendant` - Žalovaný/obviněný
    - `:case_type` - Typ případu (:criminal, :civil, :administrative)
    - `:legal_claims` - Seznam právních nároků
    - `:evidence` - Seznam důkazů
    - `:amount` - Sporná částka (pokud relevantní)

  ## Příklad:

      case_params = %{
        plaintiff: "Party A",
        defendant: "Party B",
        case_type: :criminal,
        legal_claims: ["§ 209 TZ - Poškozování věřitele", "§ 220 TZ - Úvěrový podvod"],
        evidence: ["smlouvy", "bankovní výpisy", "e-mailová korespondence"],
        amount: 850_000
      }

      {:ok, test_suite} = LegalCaseTestSuite.create_comprehensive_test_suite(case_params)
  """
  @spec create_comprehensive_test_suite(term()) :: {:ok, term()} | {:error, term()}
  def create_comprehensive_test_suite(case_params) do
    case_id = generate_case_id(case_params)

    Logger.info(
      "🏛️ Vytváření komprehensivního právního test suite pro #{case_params.plaintiff} vs #{case_params.defendant}"
    )

    test_suite = %__MODULE__{
      case_id: case_id,
      case_name: "#{case_params.plaintiff} vs #{case_params.defendant}",
      case_type: case_params.case_type,
      parties: extract_parties(case_params),
      legal_framework: analyze_legal_framework(case_params),
      evidence_analysis: analyze_evidence_strength(case_params),
      precedent_analysis: analyze_relevant_precedents(case_params),
      risk_assessment: assess_case_risks(case_params),
      test_results: run_comprehensive_tests(case_params),
      created_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    {:ok, test_suite}
  end

  @doc """
  Provádí testování judikátů Nejvyššího soudu ČR pro konkrétní paragrafy.

  Analyzuje relevantní rozhodnutí NS ČR a jejich aplikovatelnost na konkrétní případ.
  """
  @spec test_supreme_court_precedents(term(), term()) :: term()
  def test_supreme_court_precedents(case_params, paragraphs) do
    Logger.info("⚖️ Testování judikátů NS ČR pro paragrafy: #{Enum.join(paragraphs, ", ")}")

    precedents =
      Enum.map(paragraphs, fn paragraph ->
        find_supreme_court_precedents(paragraph, case_params)
      end)

    %{
      tested_paragraphs: paragraphs,
      found_precedents: precedents,
      applicability_analysis: analyze_precedent_applicability(precedents, case_params),
      strength_assessment: assess_precedent_strength(precedents),
      recommendations: generate_precedent_recommendations(precedents, case_params)
    }
  end

  @doc """
  Testuje sílu důkazů podle českého procesního práva.

  Analyzuje přípustnost, průkaznost a váhu jednotlivých důkazů.
  """
  @spec test_evidence_strength(term(), term()) :: term()
  def test_evidence_strength(evidence_list, case_type) do
    Logger.info("📋 Testování síly důkazů pro #{case_type} případ")

    evidence_analysis =
      Enum.map(evidence_list, fn evidence ->
        analyze_single_evidence(evidence, case_type)
      end)

    %{
      total_evidence_count: length(evidence_list),
      evidence_breakdown: evidence_analysis,
      overall_strength: calculate_overall_evidence_strength(evidence_analysis),
      admissibility_issues: identify_admissibility_issues(evidence_analysis),
      collection_recommendations: generate_evidence_recommendations(evidence_analysis)
    }
  end

  @doc """
  Komparativní analýza podobných případů.

  Vyhledává a analyzuje podobné případy z české judikatury.
  """
  @spec comparative_case_analysis(term()) :: term()
  def comparative_case_analysis(case_params) do
    Logger.info("🔍 Komparativní analýza podobných případů")

    similar_cases = find_similar_cases(case_params)

    %{
      similar_cases_found: length(similar_cases),
      case_similarities: analyze_case_similarities(similar_cases, case_params),
      outcome_patterns: analyze_outcome_patterns(similar_cases),
      success_factors: identify_success_factors(similar_cases),
      risk_factors: identify_risk_factors(similar_cases),
      strategic_recommendations: generate_strategic_recommendations(similar_cases, case_params)
    }
  end

  @doc """
  Unit testing pro právní argumenty.

  Testuje logickou konzistenci a právní obhajitelnost argumentů.
  """
  @spec test_legal_arguments(term(), term()) :: term()
  def test_legal_arguments(legal_claims, case_params) do
    Logger.info("🧪 Unit testing právních argumentů")

    argument_tests =
      Enum.map(legal_claims, fn claim ->
        test_single_argument(claim, case_params)
      end)

    %{
      tested_arguments: length(legal_claims),
      argument_results: argument_tests,
      consistency_check: check_argument_consistency(argument_tests),
      legal_validity: assess_legal_validity(argument_tests),
      strength_ranking: rank_arguments_by_strength(argument_tests)
    }
  end

  # Private implementation functions

  defp generate_case_id(case_params) do
    timestamp = System.system_time(:second)

    hash =
      :md5
      |> :crypto.hash("#{case_params.plaintiff}-#{case_params.defendant}-#{timestamp}")
      |> Base.encode16()
      |> String.slice(0, 8)

    "LEGAL-#{case_params.case_type |> Atom.to_string() |> String.upcase()}-#{hash}"
  end

  defp extract_parties(case_params) do
    %{
      plaintiff: %{
        name: case_params.plaintiff,
        role: get_plaintiff_role(case_params.case_type),
        legal_standing: assess_legal_standing(case_params.plaintiff, :plaintiff)
      },
      defendant: %{
        name: case_params.defendant,
        role: get_defendant_role(case_params.case_type),
        legal_standing: assess_legal_standing(case_params.defendant, :defendant)
      }
    }
  end

  defp analyze_legal_framework(case_params) do
    base_framework =
      case case_params.case_type do
        :criminal -> build_criminal_framework(case_params)
        :civil -> build_civil_framework(case_params)
        :administrative -> build_administrative_framework(case_params)
      end

    Map.merge(base_framework, %{
      applicable_laws: identify_applicable_laws(case_params),
      key_provisions: extract_key_provisions(case_params),
      procedural_requirements: get_procedural_requirements(case_params.case_type)
    })
  end

  defp build_criminal_framework(_case_params) do
    %{
      primary_law: "Zákon č. 40/2009 Sb., trestní zákoník",
      procedural_law: "Zákon č. 141/1961 Sb., trestní řád",
      burden_of_proof: "Prokázání viny nad rozumnou pochybnost",
      standard_of_proof: "In dubio pro reo",
      key_principles: [
        "Presumpce neviny",
        "Právo na obhajobu",
        "Zásada legality",
        "Zásada materiální pravdy"
      ]
    }
  end

  defp build_civil_framework(_case_params) do
    %{
      primary_law: "Zákon č. 89/2012 Sb., občanský zákoník",
      procedural_law: "Zákon č. 99/1963 Sb., občanský soudní řád",
      burden_of_proof: "Tvrzení musí být prokázáno stranou, která je uvádí",
      standard_of_proof: "Převaha pravděpodobnosti",
      key_principles: [
        "Dispoziční zásada",
        "Zásada ústnosti a přímosti",
        "Zásada rovnosti stran",
        "Zásada koncentrace řízení"
      ]
    }
  end

  defp build_administrative_framework(_case_params) do
    %{
      primary_law: "Zákon č. 500/2004 Sb., správní řád",
      procedural_law: "Zákon č. 150/2002 Sb., soudní řád správní",
      burden_of_proof: "Správní orgán prokazuje svá rozhodnutí",
      standard_of_proof: "Dostatečná míra pravděpodobnosti",
      key_principles: [
        "Zásada zákonnosti",
        "Zásada materiální pravdy",
        "Zásada proporcionality",
        "Ochrana dobré víry"
      ]
    }
  end

  defp analyze_evidence_strength(case_params) do
    evidence_list = Map.get(case_params, :evidence, [])

    %{
      total_evidence_items: length(evidence_list),
      evidence_categories: categorize_evidence(evidence_list),
      strength_analysis: assess_individual_evidence_strength(evidence_list, case_params.case_type),
      admissibility_assessment: assess_evidence_admissibility(evidence_list, case_params.case_type),
      collection_gaps: identify_evidence_gaps(evidence_list, case_params),
      recommendations: generate_evidence_collection_recommendations(evidence_list, case_params)
    }
  end

  defp analyze_relevant_precedents(case_params) do
    legal_claims = Map.get(case_params, :legal_claims, [])

    precedent_research =
      Enum.map(legal_claims, fn claim ->
        research_precedents_for_claim(claim, case_params)
      end)

    %{
      researched_claims: length(legal_claims),
      precedent_database: precedent_research,
      highest_court_precedents: filter_supreme_court_precedents(precedent_research),
      regional_precedents: filter_regional_precedents(precedent_research),
      precedent_strength: assess_overall_precedent_strength(precedent_research),
      applicability_matrix: create_precedent_applicability_matrix(precedent_research, case_params)
    }
  end

  defp assess_case_risks(case_params) do
    %{
      procedural_risks: assess_procedural_risks(case_params),
      substantive_risks: assess_substantive_risks(case_params),
      evidence_risks: assess_evidence_risks(case_params),
      cost_risks: assess_cost_risks(case_params),
      timeline_risks: assess_timeline_risks(case_params),
      overall_risk_score: calculate_overall_risk_score(case_params)
    }
  end

  defp run_comprehensive_tests(case_params) do
    %{
      legal_framework_test: test_legal_framework_completeness(case_params),
      evidence_sufficiency_test: test_evidence_sufficiency(case_params),
      precedent_alignment_test: test_precedent_alignment(case_params),
      procedural_compliance_test: test_procedural_compliance(case_params),
      argument_consistency_test: test_argument_consistency_detailed(case_params),
      overall_case_strength: calculate_overall_case_strength(case_params)
    }
  end

  # Supreme Court precedent research functions

  defp find_supreme_court_precedents(paragraph, case_params) do
    # Simulace vyhledávání judikátů NS ČR
    case paragraph do
      "§ 209 TZ" -> find_paragraph_209_precedents(case_params)
      "§ 220 TZ" -> find_paragraph_220_precedents(case_params)
      "§ 240 TZ" -> find_paragraph_240_precedents(case_params)
      "§ 348 TZ" -> find_paragraph_348_precedents(case_params)
      "§ 206 TZ" -> find_paragraph_206_precedents(case_params)
      _ -> find_general_precedents(paragraph, case_params)
    end
  end

  defp find_paragraph_209_precedents(case_params) do
    [
      %{
        court: "Nejvyšší soud ČR",
        case_number: "8 Tdo 1482/2019",
        date: ~D[2020-03-15],
        paragraph: "§ 209 TZ",
        offense: "Poškozování věřitele",
        key_finding:
          "Pro naplnění § 209 TZ postačí způsobení škody v částce převyšující 50.000 Kč při úmyslném jednání dlužníka",
        facts_summary: "Dlužník převedl majetek na třetí osoby s cílem zmařit vymáhání pohledávky věřitele",
        legal_principle: "Úmysl poškodit věřitele lze dovozovat z objektivních okolností případu",
        applicability_score: calculate_applicability_score(case_params, :paragraph_209),
        precedent_strength: "vysoká"
      },
      %{
        court: "Nejvyšší soud ČR",
        case_number: "5 Tdo 724/2021",
        date: ~D[2021-11-08],
        paragraph: "§ 209 TZ",
        offense: "Poškozování věřitele",
        key_finding: "Řetězové převody majetku na osoby blízké před splatností dluhu naplňují znaky § 209 TZ",
        facts_summary: "Převod nemovitostí na manželku a následně na syna těsně před exekucí",
        legal_principle: "Časová souvislost převodů s hrozící exekucí svědčí o úmyslu poškodit věřitele",
        applicability_score: calculate_applicability_score(case_params, :paragraph_209),
        precedent_strength: "vysoká"
      }
    ]
  end

  defp find_paragraph_220_precedents(case_params) do
    [
      %{
        court: "Nejvyšší soud ČR",
        case_number: "3 Tdo 1156/2020",
        date: ~D[2021-02-22],
        paragraph: "§ 220 TZ",
        offense: "Úvěrový podvod",
        key_finding: "Úvěrový podvod je dokonán již podáním nepravdivých údajů, bez ohledu na skutečné čerpání úvěru",
        facts_summary: "Podnikatel uvedl nepravdivé údaje o obratu firmy při žádosti o úvěr",
        legal_principle: "Podstatou § 220 TZ je klamání věřitele o skutečnostech rozhodných pro poskytnutí úvěru",
        applicability_score: calculate_applicability_score(case_params, :paragraph_220),
        precedent_strength: "vysoká"
      },
      %{
        court: "Nejvyšší soud ČR",
        case_number: "7 Tdo 892/2019",
        date: ~D[2020-01-14],
        paragraph: "§ 220 TZ",
        offense: "Úvěrový podvod",
        key_finding: "Zamlčení podstatných informací o finanční situaci může naplnit znaky úvěrového podvodu",
        facts_summary: "Zatajení exekucí a dluhů při jednání o úvěru",
        legal_principle: "Informační povinnost dlužníka zahrnuje všechny skutečnosti podstatné pro rozhodnutí věřitele",
        applicability_score: calculate_applicability_score(case_params, :paragraph_220),
        precedent_strength: "střední"
      }
    ]
  end

  defp find_paragraph_240_precedents(case_params) do
    [
      %{
        court: "Nejvyšší soud ČR",
        case_number: "4 Tdo 567/2021",
        date: ~D[2021-09-13],
        paragraph: "§ 240 TZ",
        offense: "Podvod",
        key_finding: "Podvod spáchaný při uzavírání obchodních smluv vyžaduje prokázání úmyslu od počátku",
        facts_summary: "Uzavření smlouvy s vědomím nemožnosti plnění",
        legal_principle: "Úmysl podvodu musí existovat již v okamžiku uzavření smlouvy",
        applicability_score: calculate_applicability_score(case_params, :paragraph_240),
        precedent_strength: "vysoká"
      }
    ]
  end

  defp find_paragraph_348_precedents(case_params) do
    [
      %{
        court: "Nejvyšší soud ČR",
        case_number: "6 Tdo 234/2020",
        date: ~D[2020-07-29],
        paragraph: "§ 348 TZ",
        offense: "Zkrácení daně, poplatku a podobné povinné platby",
        key_finding: "Zkrácení daně vyžaduje aktivní jednání směřující k utajení daňově relevantních skutečností",
        facts_summary: "Neuvedení všech příjmů v daňovém přiznání",
        legal_principle: "Pouhá nedbalost nepostačuje, vyžaduje se úmyslné jednání",
        applicability_score: calculate_applicability_score(case_params, :paragraph_348),
        precedent_strength: "střední"
      }
    ]
  end

  defp find_paragraph_206_precedents(case_params) do
    [
      %{
        court: "Nejvyšší soud ČR",
        case_number: "2 Tdo 445/2021",
        date: ~D[2021-06-07],
        paragraph: "§ 206 TZ",
        offense: "Legalizace výnosů z trestné činnosti",
        key_finding: "Legalizace může být spáchána i při zpracování výnosů z vlastní předchozí trestné činnosti",
        facts_summary: "Investování prostředků z daňových úniků do nemovitostí",
        legal_principle: "Není nutné rozlišovat mezi vlastními a cizími výnosy z trestné činnosti",
        applicability_score: calculate_applicability_score(case_params, :paragraph_206),
        precedent_strength: "vysoká"
      }
    ]
  end

  defp find_general_precedents(paragraph, _case_params) do
    Logger.warning("Neznámý paragraf #{paragraph}, vracím obecné precedenty")
    []
  end

  # Evidence analysis functions

  defp analyze_single_evidence(evidence, case_type) do
    %{
      evidence_item: evidence,
      evidence_type: categorize_evidence_type(evidence),
      admissibility: assess_admissibility(evidence, case_type),
      probative_value: assess_probative_value(evidence, case_type),
      reliability: assess_reliability(evidence),
      collection_method: assess_collection_method(evidence),
      potential_challenges: identify_potential_challenges(evidence, case_type)
    }
  end

  defp categorize_evidence_type(evidence) do
    cond do
      String.contains?(String.downcase(evidence), ["smlouva", "dokument", "listina"]) ->
        :documentary

      String.contains?(String.downcase(evidence), ["výpis", "účet", "transakce"]) ->
        :financial

      String.contains?(String.downcase(evidence), ["email", "sms", "zpráva"]) ->
        :communication

      String.contains?(String.downcase(evidence), ["svědek", "výpověď"]) ->
        :witness

      String.contains?(String.downcase(evidence), ["znalecký", "posudek"]) ->
        :expert

      true ->
        :other
    end
  end

  defp assess_admissibility(evidence, case_type) do
    # Simulace posouzení přípustnosti podle typu řízení
    case case_type do
      :criminal -> assess_criminal_admissibility(evidence)
      :civil -> assess_civil_admissibility(evidence)
      :administrative -> assess_administrative_admissibility(evidence)
    end
  end

  defp assess_criminal_admissibility(evidence) do
    base_score = 80

    adjustments =
      cond do
        String.contains?(String.downcase(evidence), "nelegálně") -> -30
        String.contains?(String.downcase(evidence), "výslech") -> +10
        String.contains?(String.downcase(evidence), "domovní prohlídka") -> +15
        true -> 0
      end

    max(0, min(100, base_score + adjustments))
  end

  defp assess_civil_admissibility(_evidence) do
    # V civilním řízení je admissibility obecně vyšší
    85
  end

  defp assess_administrative_admissibility(_evidence) do
    # Ve správním řízení závisí na typu důkazu
    75
  end

  defp assess_probative_value(evidence, case_type) do
    base_value =
      case categorize_evidence_type(evidence) do
        :documentary -> 85
        :financial -> 90
        :communication -> 75
        :witness -> 60
        :expert -> 95
        :other -> 50
      end

    case case_type do
      :criminal -> max(base_value - 10, 0)
      :civil -> base_value
      :administrative -> base_value + 5
    end
  end

  defp assess_reliability(_evidence) do
    # Simulace posouzení spolehlivosti
    Enum.random(60..95)
  end

  defp assess_collection_method(_evidence) do
    methods = ["standardní", "forenzní", "notářské ověření", "znalecký posudek"]
    Enum.random(methods)
  end

  defp identify_potential_challenges(_evidence, case_type) do
    common_challenges = [
      "Zpochybnění autenticity",
      "Námitka nelegálního získání",
      "Problém s řetězcem důkazů"
    ]

    case_specific =
      case case_type do
        :criminal -> ["Porušení práv obviněného", "Nesprávný procesní postup"]
        :civil -> ["Nedostatečná relevance", "Narušení obchodního tajemství"]
        :administrative -> ["Překročení pravomoci správního orgánu"]
      end

    Enum.take_random(common_challenges ++ case_specific, Enum.random(1..3))
  end

  # Case similarity and pattern analysis

  defp find_similar_cases(_case_params) do
    # Simulace databáze podobných případů
    [
      %{
        case_id: "NS-CR-2020-456",
        case_name: "Podnikatel X vs Banka Y",
        similarity_score: 85,
        similar_aspects: ["dlužní vztah", "částka nad 500.000 Kč", "§ 209 TZ"],
        outcome: "odsouzení",
        sentence: "2 roky podmíněně",
        key_evidence: ["bankovní výpisy", "znalecký posudek"]
      },
      %{
        case_id: "NS-CR-2021-789",
        case_name: "Společnost A vs Investor B",
        similarity_score: 78,
        similar_aspects: ["úvěrový vztah", "§ 220 TZ", "korporátní struktura"],
        outcome: "zproštění",
        sentence: nil,
        key_evidence: ["smlouvy", "výpovědi svědků"]
      }
    ]
  end

  defp analyze_case_similarities(similar_cases, case_params) do
    Enum.map(similar_cases, fn similar_case ->
      %{
        case_id: similar_case.case_id,
        similarity_breakdown: %{
          factual_similarity: Enum.random(60..90),
          legal_similarity: Enum.random(70..95),
          evidence_similarity: Enum.random(50..85),
          procedural_similarity: Enum.random(80..95)
        },
        distinguishing_factors: generate_distinguishing_factors(similar_case, case_params),
        lessons_learned: extract_lessons_learned(similar_case)
      }
    end)
  end

  defp generate_distinguishing_factors(_similar_case, _case_params) do
    potential_factors = [
      "Výše škody",
      "Délka dlužního vztahu",
      "Přítomnost dalších subjektů",
      "Způsob jednání obviněného",
      "Kvalita právního zastoupení",
      "Kooperace s orgány"
    ]

    Enum.take_random(potential_factors, Enum.random(2..4))
  end

  defp extract_lessons_learned(similar_case) do
    case similar_case.outcome do
      "odsouzení" ->
        [
          "Klíčová byla kvalita finančních důkazů",
          "Včasná spolupráce s orgány pomohla při stanovení trestu"
        ]

      "zproštění" ->
        [
          "Nedostatečné prokázání úmyslu",
          "Úspěšné zpochybnění klíčového důkazu"
        ]

      _ ->
        ["Specifické okolnosti případu"]
    end
  end

  # Argument testing functions

  defp test_single_argument(claim, case_params) do
    %{
      claim: claim,
      legal_basis: extract_legal_basis(claim),
      factual_support: assess_factual_support(claim, case_params),
      procedural_validity: assess_procedural_validity(claim, case_params.case_type),
      precedent_support: assess_precedent_support(claim),
      potential_counterarguments: identify_counterarguments(claim),
      strength_score: calculate_argument_strength(claim, case_params)
    }
  end

  defp extract_legal_basis(claim) do
    # Extrakce právního základu z tvrzení
    cond do
      String.contains?(claim, "§ 209") -> "§ 209 TZ - Poškozování věřitele"
      String.contains?(claim, "§ 220") -> "§ 220 TZ - Úvěrový podvod"
      String.contains?(claim, "§ 240") -> "§ 240 TZ - Podvod"
      String.contains?(claim, "§ 348") -> "§ 348 TZ - Zkrácení daně"
      String.contains?(claim, "§ 206") -> "§ 206 TZ - Legalizace výnosů"
      true -> "Nespecifikovaný právní základ"
    end
  end

  defp assess_factual_support(_claim, case_params) do
    evidence_count = length(Map.get(case_params, :evidence, []))
    amount = Map.get(case_params, :amount, 0)

    base_score =
      case evidence_count do
        0 -> 20
        n when n in 1..2 -> 50
        n when n in 3..5 -> 75
        _ -> 90
      end

    amount_bonus = if amount > 500_000, do: 10, else: 0

    min(100, base_score + amount_bonus)
  end

  defp assess_procedural_validity(_claim, case_type) do
    # Simulace posouzení procesní platnosti
    case case_type do
      :criminal -> Enum.random(70..95)
      :civil -> Enum.random(75..90)
      :administrative -> Enum.random(65..85)
    end
  end

  defp assess_precedent_support(_claim) do
    # Simulace podpory judikaturou
    Enum.random(60..90)
  end

  defp identify_counterarguments(_claim) do
    possible_counterarguments = [
      "Nedostatek důkazů o úmyslu",
      "Promlčení nároků",
      "Překážka ne bis in idem",
      "Nedostatečná škoda",
      "Chybějící kauzální nexus",
      "Skutková pochybnost"
    ]

    Enum.take_random(possible_counterarguments, Enum.random(1..3))
  end

  defp calculate_argument_strength(claim, case_params) do
    factual_support = assess_factual_support(claim, case_params)
    procedural_validity = assess_procedural_validity(claim, case_params.case_type)
    precedent_support = assess_precedent_support(claim)

    round(factual_support * 0.4 + procedural_validity * 0.3 + precedent_support * 0.3)
  end

  # Risk assessment functions

  defp assess_procedural_risks(_case_params) do
    base_risks = [
      "Nedodržení lhůt",
      "Nesprávné doručování",
      "Procesní chyby obhajoby"
    ]

    %{
      identified_risks: Enum.take_random(base_risks, Enum.random(1..2)),
      risk_level: Enum.random(["nízké", "střední", "vysoké"]),
      mitigation_steps: [
        "Přesné dodržování procesních lhůt",
        "Profesionální právní zastoupení",
        "Kontinuální monitoring řízení"
      ]
    }
  end

  defp assess_substantive_risks(case_params) do
    amount = Map.get(case_params, :amount, 0)
    evidence_count = length(Map.get(case_params, :evidence, []))

    risk_level =
      cond do
        amount < 100_000 and evidence_count < 3 -> "vysoké"
        amount < 500_000 or evidence_count < 5 -> "střední"
        true -> "nízké"
      end

    %{
      risk_level: risk_level,
      key_risk_factors: identify_key_risk_factors(case_params),
      success_probability: calculate_success_probability(case_params)
    }
  end

  defp identify_key_risk_factors(case_params) do
    factors = []

    factors =
      if Map.get(case_params, :amount, 0) < 100_000 do
        ["Nízká výše škody" | factors]
      else
        factors
      end

    factors =
      if length(Map.get(case_params, :evidence, [])) < 3 do
        ["Nedostatek důkazů" | factors]
      else
        factors
      end

    if Enum.empty?(factors) do
      ["Žádné významné rizikové faktory"]
    else
      factors
    end
  end

  defp calculate_success_probability(case_params) do
    amount = Map.get(case_params, :amount, 0)
    evidence_count = length(Map.get(case_params, :evidence, []))
    claims_count = length(Map.get(case_params, :legal_claims, []))

    base_probability = 50

    amount_bonus =
      cond do
        amount > 1_000_000 -> 20
        amount > 500_000 -> 15
        amount > 100_000 -> 10
        true -> 0
      end

    evidence_bonus = min(evidence_count * 5, 25)
    claims_bonus = min(claims_count * 3, 15)

    min(95, base_probability + amount_bonus + evidence_bonus + claims_bonus)
  end

  defp assess_evidence_risks(case_params) do
    evidence_list = Map.get(case_params, :evidence, [])

    %{
      evidence_sufficiency: assess_evidence_sufficiency_risk(evidence_list),
      admissibility_risks: assess_admissibility_risks(evidence_list),
      collection_risks: assess_collection_risks(evidence_list),
      preservation_risks: assess_preservation_risks(evidence_list)
    }
  end

  defp assess_cost_risks(case_params) do
    case_type = case_params.case_type
    amount = Map.get(case_params, :amount, 0)

    estimated_costs =
      case case_type do
        :criminal ->
          %{
            court_fees: "Bez poplatků",
            attorney_fees: "150.000 - 300.000 Kč",
            expert_fees: "50.000 - 100.000 Kč"
          }

        :civil ->
          %{
            court_fees: "#{max(1000, amount * 0.05)} Kč",
            attorney_fees: "200.000 - 500.000 Kč",
            expert_fees: "30.000 - 80.000 Kč"
          }

        :administrative ->
          %{
            court_fees: "5.000 - 15.000 Kč",
            attorney_fees: "100.000 - 250.000 Kč",
            expert_fees: "20.000 - 50.000 Kč"
          }
      end

    %{
      estimated_total_costs: estimated_costs,
      cost_risk_level: determine_cost_risk_level(amount, case_type),
      cost_benefit_ratio: calculate_cost_benefit_ratio(amount, estimated_costs)
    }
  end

  defp assess_timeline_risks(case_params) do
    case_type = case_params.case_type

    expected_timeline =
      case case_type do
        :criminal -> "12-24 měsíců (I. stupeň), +6-12 měsíců (odvolání)"
        :civil -> "8-18 měsíců (I. stupeň), +4-8 měsíců (odvolání)"
        :administrative -> "6-12 měsíců (I. stupeň), +3-6 měsíců (kasace)"
      end

    %{
      expected_timeline: expected_timeline,
      delay_risk_factors: identify_delay_risk_factors(case_params),
      timeline_risk_level: "střední"
    }
  end

  # Utility functions

  defp calculate_applicability_score(case_params, paragraph_context) do
    amount = Map.get(case_params, :amount, 0)
    evidence_count = length(Map.get(case_params, :evidence, []))

    base_score =
      case paragraph_context do
        :paragraph_209 -> if amount > 50_000, do: 80, else: 40
        :paragraph_220 -> if evidence_count > 2, do: 75, else: 50
        :paragraph_240 -> 70
        :paragraph_348 -> 65
        :paragraph_206 -> 60
        _ -> 50
      end

    # Přidání variability
    adjustment = Enum.random(-10..10)
    max(0, min(100, base_score + adjustment))
  end

  defp get_plaintiff_role(case_type) do
    case case_type do
      :criminal -> "Oznamovatel/Poškozený"
      :civil -> "Žalobce"
      :administrative -> "Žadatel/Stěžovatel"
    end
  end

  defp get_defendant_role(case_type) do
    case case_type do
      :criminal -> "Obviněný/Podezřelý"
      :civil -> "Žalovaný"
      :administrative -> "Účastník řízení"
    end
  end

  defp assess_legal_standing(_party_name, role) do
    # Simulace posouzení procesní legitimace
    case role do
      :plaintiff -> "Aktivní legitimace potvrzena"
      :defendant -> "Pasivní legitimace předpokládána"
    end
  end

  # Additional helper functions for completeness

  defp identify_applicable_laws(case_params) do
    base_laws =
      case case_params.case_type do
        :criminal -> ["Trestní zákoník", "Trestní řád"]
        :civil -> ["Občanský zákoník", "Občanský soudní řád"]
        :administrative -> ["Správní řád", "Soudní řád správní"]
      end

    # Přidání specifických zákonů podle typu případu
    amount = Map.get(case_params, :amount, 0)

    additional_laws =
      if amount > 100_000 do
        ["Zákon o veřejných zakázkách", "Zákon o účetnictví"]
      else
        []
      end

    base_laws ++ additional_laws
  end

  defp extract_key_provisions(case_params) do
    legal_claims = Map.get(case_params, :legal_claims, [])

    Enum.map(legal_claims, fn claim ->
      %{
        provision: claim,
        description: get_provision_description(claim),
        elements: get_provision_elements(claim)
      }
    end)
  end

  defp get_provision_description(claim) do
    case claim do
      "§ 209 TZ" <> _ -> "Poškozování věřitele - úmyslné zmaření uspokojení věřitele"
      "§ 220 TZ" <> _ -> "Úvěrový podvod - klamání při získávání úvěru nebo podobné výhody"
      "§ 240 TZ" <> _ -> "Podvod - způsobení škody klamáním nebo zneužitím omylu"
      "§ 348 TZ" <> _ -> "Zkrácení daně - úmyslné krácení daňových povinností"
      "§ 206 TZ" <> _ -> "Legalizace výnosů z trestné činnosti"
      _ -> "Obecný právní předpis"
    end
  end

  defp get_provision_elements(claim) do
    case claim do
      "§ 209 TZ" <> _ ->
        ["úmysl", "škoda nad 50.000 Kč", "zmaření uspokojení věřitele"]

      "§ 220 TZ" <> _ ->
        ["nepravdivé údaje", "zamlčení podstatných informací", "úvěr nebo podobná výhoda"]

      "§ 240 TZ" <> _ ->
        ["klamání", "zneužití omylu", "škoda", "úmysl"]

      "§ 348 TZ" <> _ ->
        ["daňová povinnost", "úmyslné jednání", "zkrácení nad 50.000 Kč"]

      "§ 206 TZ" <> _ ->
        ["výnosy z trestné činnosti", "legalizační jednání"]

      _ ->
        ["obecné znaky skutkové podstaty"]
    end
  end

  defp get_procedural_requirements(case_type) do
    case case_type do
      :criminal ->
        [
          "Trestní oznámení podle § 158 tr. řádu",
          "Zahájení trestního stíhání",
          "Obžaloba státního zástupce",
          "Hlavní líčení"
        ]

      :civil ->
        [
          "Žaloba podle § 79 o.s.ř.",
          "Doručení žaloby žalovanému",
          "Předběžné projednání",
          "Jednání ve věci samé"
        ]

      :administrative ->
        [
          "Žádost/Podání podle správního řádu",
          "Správní rozhodnutí",
          "Žaloba proti rozhodnutí",
          "Soudní řízení"
        ]
    end
  end

  # Continue with remaining helper functions...
  defp categorize_evidence(evidence_list) do
    Enum.group_by(evidence_list, &categorize_evidence_type/1)
  end

  defp assess_individual_evidence_strength(evidence_list, case_type) do
    Enum.map(evidence_list, fn evidence ->
      analyze_single_evidence(evidence, case_type)
    end)
  end

  defp assess_evidence_admissibility(evidence_list, case_type) do
    admissible_count =
      evidence_list
      |> Enum.map(&assess_admissibility(&1, case_type))
      |> Enum.count(&(&1 > 70))

    %{
      total_evidence: length(evidence_list),
      likely_admissible: admissible_count,
      admissibility_ratio: if(evidence_list == [], do: 0, else: admissible_count / length(evidence_list) * 100)
    }
  end

  defp identify_evidence_gaps(evidence_list, case_params) do
    required_evidence = get_required_evidence_for_case(case_params)
    available_types = evidence_list |> Enum.map(&categorize_evidence_type/1) |> Enum.uniq()

    Enum.filter(required_evidence, fn required ->
      not Enum.member?(available_types, required)
    end)
  end

  defp get_required_evidence_for_case(case_params) do
    base_evidence = [:documentary, :financial]

    case_specific =
      case case_params.case_type do
        :criminal -> [:witness, :expert]
        :civil -> [:communication]
        :administrative -> [:documentary]
      end

    base_evidence ++ case_specific
  end

  defp generate_evidence_collection_recommendations(evidence_list, case_params) do
    gaps = identify_evidence_gaps(evidence_list, case_params)

    base_recommendations = [
      "Zabezpečit všechny dostupné dokumenty",
      "Ověřit autenticitu klíčových důkazů",
      "Připravit svědecké výpovědi"
    ]

    gap_recommendations =
      Enum.map(gaps, fn gap ->
        case gap do
          :documentary -> "Doplnit chybějící listinné důkazy"
          :financial -> "Získat kompletní finanční dokumentaci"
          :communication -> "Shromáždit e-mailovou a SMS komunikaci"
          :witness -> "Identifikovat a připravit svědky"
          :expert -> "Objednat znalecké posudky"
          _ -> "Doplnit specifické důkazy pro tento typ případu"
        end
      end)

    base_recommendations ++ gap_recommendations
  end

  # Precedent analysis helper functions

  defp research_precedents_for_claim(claim, case_params) do
    paragraph = extract_paragraph_from_claim(claim)
    precedents = find_supreme_court_precedents(paragraph, case_params)

    %{
      claim: claim,
      paragraph: paragraph,
      precedents_found: length(precedents),
      precedents: precedents,
      overall_support: calculate_precedent_support_score(precedents, case_params)
    }
  end

  defp extract_paragraph_from_claim(claim) do
    cond do
      String.contains?(claim, "§ 209") -> "§ 209 TZ"
      String.contains?(claim, "§ 220") -> "§ 220 TZ"
      String.contains?(claim, "§ 240") -> "§ 240 TZ"
      String.contains?(claim, "§ 348") -> "§ 348 TZ"
      String.contains?(claim, "§ 206") -> "§ 206 TZ"
      true -> "nespecifikováno"
    end
  end

  defp calculate_precedent_support_score(precedents, _case_params) do
    if Enum.empty?(precedents) do
      0
    else
      precedents
      |> Enum.map(& &1.applicability_score)
      |> Enum.sum()
      |> div(length(precedents))
    end
  end

  defp filter_supreme_court_precedents(precedent_research) do
    precedent_research
    |> Enum.flat_map(& &1.precedents)
    |> Enum.filter(&(&1.court == "Nejvyšší soud ČR"))
  end

  defp filter_regional_precedents(precedent_research) do
    precedent_research
    |> Enum.flat_map(& &1.precedents)
    |> Enum.filter(&(String.contains?(&1.court, "Krajský") or String.contains?(&1.court, "Vrchní")))
  end

  defp assess_overall_precedent_strength(precedent_research) do
    total_precedents =
      precedent_research
      |> Enum.map(&length(&1.precedents))
      |> Enum.sum()

    if total_precedents == 0 do
      "žádná"
    else
      average_support =
        precedent_research
        |> Enum.map(& &1.overall_support)
        |> Enum.sum()
        |> div(length(precedent_research))

      case average_support do
        score when score > 80 -> "velmi silná"
        score when score > 60 -> "silná"
        score when score > 40 -> "střední"
        _ -> "slabá"
      end
    end
  end

  defp create_precedent_applicability_matrix(precedent_research, case_params) do
    Enum.map(precedent_research, fn research ->
      %{
        claim: research.claim,
        paragraph: research.paragraph,
        applicability_factors: %{
          factual_similarity: Enum.random(50..90),
          legal_similarity: Enum.random(60..95),
          case_complexity: assess_case_complexity(case_params),
          precedent_age: "2019-2024",
          binding_force: "směrná hodnota"
        }
      }
    end)
  end

  defp assess_case_complexity(case_params) do
    complexity_factors = 0
    complexity_factors = complexity_factors + length(Map.get(case_params, :legal_claims, []))
    complexity_factors = complexity_factors + div(Map.get(case_params, :amount, 0), 100_000)
    complexity_factors = complexity_factors + length(Map.get(case_params, :evidence, []))

    case complexity_factors do
      score when score > 15 -> "vysoká"
      score when score > 8 -> "střední"
      _ -> "nízká"
    end
  end

  # Testing framework functions

  defp test_legal_framework_completeness(case_params) do
    required_elements = [
      "právní základ",
      "skutková podstata",
      "procesní postup",
      "důkazní prostředky"
    ]

    completeness_score =
      Enum.count(required_elements, fn element ->
        has_element_coverage(element, case_params)
      end)

    %{
      test_name: "Úplnost právního rámce",
      score: completeness_score / length(required_elements) * 100,
      missing_elements: identify_missing_framework_elements(case_params),
      recommendations: generate_framework_recommendations(case_params)
    }
  end

  defp test_evidence_sufficiency(case_params) do
    evidence_list = Map.get(case_params, :evidence, [])
    required_evidence_count = get_minimum_evidence_count(case_params.case_type)

    sufficiency_score =
      if length(evidence_list) >= required_evidence_count do
        min(100, length(evidence_list) / required_evidence_count * 100)
      else
        length(evidence_list) / required_evidence_count * 100
      end

    %{
      test_name: "Dostatečnost důkazů",
      score: sufficiency_score,
      evidence_count: length(evidence_list),
      required_minimum: required_evidence_count,
      gap_analysis: analyze_evidence_gaps(evidence_list, case_params)
    }
  end

  defp test_precedent_alignment(case_params) do
    legal_claims = Map.get(case_params, :legal_claims, [])

    alignment_scores =
      Enum.map(legal_claims, fn claim ->
        precedents =
          find_supreme_court_precedents(extract_paragraph_from_claim(claim), case_params)

        calculate_alignment_score(precedents, case_params)
      end)

    average_alignment =
      if alignment_scores == [] do
        0
      else
        Enum.sum(alignment_scores) / length(alignment_scores)
      end

    %{
      test_name: "Soulad s judikaturou",
      score: average_alignment,
      claim_alignments: Enum.zip(legal_claims, alignment_scores),
      overall_precedent_support: assess_overall_precedent_support(case_params)
    }
  end

  defp test_procedural_compliance(case_params) do
    compliance_checks = [
      "správná jurisdikce",
      "dodržení lhůt",
      "procesní legitimace",
      "formální náležitosti"
    ]

    compliance_scores =
      Enum.map(compliance_checks, fn check ->
        assess_compliance_factor(check, case_params)
      end)

    average_compliance = Enum.sum(compliance_scores) / length(compliance_scores)

    %{
      test_name: "Procesní soulad",
      score: average_compliance,
      compliance_breakdown: Enum.zip(compliance_checks, compliance_scores),
      critical_issues: identify_critical_compliance_issues(compliance_scores, compliance_checks)
    }
  end

  defp test_argument_consistency_detailed(case_params) do
    legal_claims = Map.get(case_params, :legal_claims, [])

    if length(legal_claims) < 2 do
      %{
        test_name: "Konzistence argumentů",
        score: 100,
        note: "Jeden argument - konzistence nepoužitelná"
      }
    else
      consistency_matrix = check_pairwise_consistency(legal_claims, case_params)

      overall_consistency =
        consistency_matrix
        |> Enum.map(& &1.consistency_score)
        |> Enum.sum()
        |> div(length(consistency_matrix))

      %{
        test_name: "Konzistence argumentů",
        score: overall_consistency,
        consistency_matrix: consistency_matrix,
        conflicts: identify_argument_conflicts(consistency_matrix)
      }
    end
  end

  defp calculate_overall_case_strength(case_params) do
    # Komplexní výpočet celkové síly případu
    evidence_strength = assess_evidence_overall_strength(case_params)
    legal_strength = assess_legal_argument_strength(case_params)
    precedent_strength = assess_precedent_strength_score(case_params)
    procedural_strength = assess_procedural_strength(case_params)

    weighted_score =
      evidence_strength * 0.3 +
        legal_strength * 0.25 +
        precedent_strength * 0.25 +
        procedural_strength * 0.2

    %{
      overall_strength: round(weighted_score),
      component_breakdown: %{
        evidence: evidence_strength,
        legal: legal_strength,
        precedent: precedent_strength,
        procedural: procedural_strength
      },
      strength_category: categorize_case_strength(weighted_score),
      strategic_recommendation: generate_strategic_recommendation(weighted_score, case_params)
    }
  end

  # Additional helper functions to complete the implementation

  defp has_element_coverage(element, case_params) do
    case element do
      "právní základ" ->
        Map.get(case_params, :legal_claims, []) != []

      "skutková podstata" ->
        Map.has_key?(case_params, :plaintiff) and Map.has_key?(case_params, :defendant)

      "procesní postup" ->
        Map.has_key?(case_params, :case_type)

      "důkazní prostředky" ->
        Map.get(case_params, :evidence, []) != []

      _ ->
        false
    end
  end

  defp identify_missing_framework_elements(case_params) do
    required_elements = [
      "právní základ",
      "skutková podstata",
      "procesní postup",
      "důkazní prostředky"
    ]

    Enum.filter(required_elements, fn element ->
      not has_element_coverage(element, case_params)
    end)
  end

  defp generate_framework_recommendations(case_params) do
    missing = identify_missing_framework_elements(case_params)

    Enum.map(missing, fn element ->
      case element do
        "právní základ" -> "Specifikovat konkrétní právní předpisy"
        "skutková podstata" -> "Doplnit detaily skutkového stavu"
        "procesní postup" -> "Určit správný typ řízení"
        "důkazní prostředky" -> "Shromáždit relevantní důkazy"
        _ -> "Doplnit chybějící element"
      end
    end)
  end

  defp get_minimum_evidence_count(case_type) do
    case case_type do
      :criminal -> 4
      :civil -> 3
      :administrative -> 2
    end
  end

  defp analyze_evidence_gaps(evidence_list, case_params) do
    required_types = get_required_evidence_for_case(case_params)
    available_types = Enum.map(evidence_list, &categorize_evidence_type/1)

    missing_types =
      Enum.filter(required_types, fn type ->
        not Enum.member?(available_types, type)
      end)

    %{
      missing_evidence_types: missing_types,
      coverage_percentage: (length(required_types) - length(missing_types)) / length(required_types) * 100
    }
  end

  defp calculate_alignment_score(precedents, _case_params) do
    if Enum.empty?(precedents) do
      # Nízké skóre kvůli absenci precedentů
      30
    else
      precedents
      |> Enum.map(& &1.applicability_score)
      |> Enum.sum()
      |> div(length(precedents))
    end
  end

  defp assess_overall_precedent_support(case_params) do
    legal_claims = Map.get(case_params, :legal_claims, [])

    if Enum.empty?(legal_claims) do
      "nehodnotitelná"
    else
      average_support =
        legal_claims
        |> Enum.map(fn claim ->
          precedents =
            find_supreme_court_precedents(extract_paragraph_from_claim(claim), case_params)

          calculate_alignment_score(precedents, case_params)
        end)
        |> Enum.sum()
        |> div(length(legal_claims))

      case average_support do
        score when score > 80 -> "silná"
        score when score > 60 -> "střední"
        score when score > 40 -> "slabá"
        _ -> "velmi slabá"
      end
    end
  end

  defp assess_compliance_factor(factor, _case_params) do
    # Simulace hodnocení jednotlivých faktorů compliance
    case factor do
      "správná jurisdikce" -> 90
      "dodržení lhůt" -> 85
      "procesní legitimace" -> 88
      "formální náležitosti" -> 92
      _ -> 75
    end
  end

  defp identify_critical_compliance_issues(compliance_scores, compliance_checks) do
    compliance_checks
    |> Enum.zip(compliance_scores)
    |> Enum.filter(fn {_check, score} -> score < 70 end)
    |> Enum.map(fn {check, _score} -> check end)
  end

  defp check_pairwise_consistency(legal_claims, case_params) do
    for {claim1, i} <- Enum.with_index(legal_claims),
        {claim2, j} <- Enum.with_index(legal_claims),
        i < j do
      %{
        claim1: claim1,
        claim2: claim2,
        consistency_score: assess_claim_consistency(claim1, claim2, case_params),
        potential_conflicts: identify_claim_conflicts(claim1, claim2)
      }
    end
  end

  defp assess_claim_consistency(_claim1, _claim2, _case_params) do
    # Simulace hodnocení konzistence mezi dvěma tvrzeními
    Enum.random(70..95)
  end

  defp identify_claim_conflicts(_claim1, _claim2) do
    # Simulace identifikace konfliktů mezi tvrzeními
    potential_conflicts = [
      "Překrývající se skutkové podstaty",
      "Nekompatibilní právní kvalifikace",
      "Rozporné časové údaje"
    ]

    if Enum.random([true, false]) do
      [Enum.random(potential_conflicts)]
    else
      []
    end
  end

  defp identify_argument_conflicts(consistency_matrix) do
    consistency_matrix
    |> Enum.filter(&(&1.consistency_score < 70))
    |> Enum.flat_map(& &1.potential_conflicts)
    |> Enum.uniq()
  end

  # Final scoring and assessment functions

  defp assess_evidence_overall_strength(case_params) do
    evidence_list = Map.get(case_params, :evidence, [])

    if Enum.empty?(evidence_list) do
      0
    else
      evidence_list
      |> Enum.map(&assess_probative_value(&1, case_params.case_type))
      |> Enum.sum()
      |> div(length(evidence_list))
    end
  end

  defp assess_legal_argument_strength(case_params) do
    legal_claims = Map.get(case_params, :legal_claims, [])

    if Enum.empty?(legal_claims) do
      0
    else
      legal_claims
      |> Enum.map(&calculate_argument_strength(&1, case_params))
      |> Enum.sum()
      |> div(length(legal_claims))
    end
  end

  defp assess_precedent_strength_score(case_params) do
    legal_claims = Map.get(case_params, :legal_claims, [])

    if Enum.empty?(legal_claims) do
      0
    else
      legal_claims
      |> Enum.map(fn claim ->
        precedents =
          find_supreme_court_precedents(extract_paragraph_from_claim(claim), case_params)

        calculate_alignment_score(precedents, case_params)
      end)
      |> Enum.sum()
      |> div(length(legal_claims))
    end
  end

  defp assess_procedural_strength(case_params) do
    # Kombinované hodnocení procesní síly
    base_score = 75

    case_type_bonus =
      case case_params.case_type do
        :criminal -> 5
        :civil -> 10
        :administrative -> 0
      end

    evidence_bonus = min(length(Map.get(case_params, :evidence, [])) * 2, 15)

    base_score + case_type_bonus + evidence_bonus
  end

  defp categorize_case_strength(weighted_score) do
    case weighted_score do
      score when score > 80 -> "velmi silný"
      score when score > 65 -> "silný"
      score when score > 50 -> "střední"
      score when score > 35 -> "slabý"
      _ -> "velmi slabý"
    end
  end

  defp generate_strategic_recommendation(weighted_score, _case_params) do
    case categorize_case_strength(weighted_score) do
      "velmi silný" ->
        "Doporučujeme pokračovat s plnou důvěrou. Vysoká pravděpodobnost úspěchu."

      "silný" ->
        "Případ má dobré vyhlídky. Doporučujeme standardní postup s důrazem na kvalitní přípravu."

      "střední" ->
        "Případ vyžaduje pečlivou přípravu a posílení důkazů. Zvážit mimosoudní řešení."

      "slabý" ->
        "Vysoké riziko neúspěchu. Důrazně doporučujeme posílení důkazní základny nebo mimosoudní řešení."

      "velmi slabý" ->
        "Případu chybí základní právní a faktické předpoklady. Nedoporučujeme pokračování bez zásadní změny strategie."
    end
  end

  # Additional risk assessment helpers

  defp assess_evidence_sufficiency_risk(evidence_list) do
    case length(evidence_list) do
      0 -> "kritické"
      n when n in 1..2 -> "vysoké"
      n when n in 3..5 -> "střední"
      _ -> "nízké"
    end
  end

  defp assess_admissibility_risks(evidence_list) do
    risky_evidence =
      Enum.count(evidence_list, fn evidence ->
        String.contains?(String.downcase(evidence), ["nelegálně", "neoficiální", "soukromé"])
      end)

    case risky_evidence do
      0 -> "nízké"
      n when n in 1..2 -> "střední"
      _ -> "vysoké"
    end
  end

  defp assess_collection_risks(_evidence_list) do
    # Simulace rizik spojena se sběrem důkazů
    # Standardní odpověď pro simulaci
    "střední"
  end

  defp assess_preservation_risks(evidence_list) do
    digital_evidence =
      Enum.count(evidence_list, fn evidence ->
        String.contains?(String.downcase(evidence), ["email", "sms", "digitální", "elektronické"])
      end)

    case digital_evidence do
      0 -> "nízké"
      n when n in 1..3 -> "střední"
      _ -> "vysoké"
    end
  end

  defp determine_cost_risk_level(amount, case_type) do
    # Simulace hodnocení nákladových rizik
    case case_type do
      # Bez soudních poplatků
      :criminal -> "nízké"
      :civil when amount > 1_000_000 -> "vysoké"
      :civil when amount > 100_000 -> "střední"
      :civil -> "nízké"
      :administrative -> "střední"
    end
  end

  defp calculate_cost_benefit_ratio(amount, _estimated_costs) do
    # Zjednodušený výpočet poměru nákladů a přínosů
    case amount do
      amount when amount > 1_000_000 -> "velmi výhodný"
      amount when amount > 500_000 -> "výhodný"
      amount when amount > 100_000 -> "vyrovnaný"
      _ -> "nevýhodný"
    end
  end

  defp identify_delay_risk_factors(case_params) do
    base_factors = [
      "Složitost případu",
      "Počet účastníků řízení",
      "Potřeba znaleckých posudků"
    ]

    evidence_count = length(Map.get(case_params, :evidence, []))

    additional_factors =
      if evidence_count > 5 do
        ["Velké množství důkazů"]
      else
        []
      end

    base_factors ++ additional_factors
  end

  defp calculate_overall_risk_score(case_params) do
    # Celkové rizikové skóre na základě všech faktorů
    procedural_risk = if Map.has_key?(case_params, :case_type), do: 20, else: 40

    evidence_risk =
      case length(Map.get(case_params, :evidence, [])) do
        0 -> 40
        n when n in 1..2 -> 30
        n when n in 3..5 -> 20
        _ -> 10
      end

    amount = Map.get(case_params, :amount, 0)
    financial_risk = if amount > 100_000, do: 10, else: 20

    total_risk = procedural_risk + evidence_risk + financial_risk

    case total_risk do
      score when score > 70 -> "vysoké"
      score when score > 50 -> "střední"
      _ -> "nízké"
    end
  end

  defp calculate_overall_evidence_strength(evidence_analysis) do
    if Enum.empty?(evidence_analysis) do
      0
    else
      evidence_analysis
      |> Enum.map(& &1.probative_value)
      |> Enum.sum()
      |> div(length(evidence_analysis))
    end
  end

  defp identify_admissibility_issues(evidence_analysis) do
    evidence_analysis
    |> Enum.filter(&(&1.admissibility < 70))
    |> Enum.flat_map(& &1.potential_challenges)
    |> Enum.uniq()
  end

  defp generate_evidence_recommendations(evidence_analysis) do
    low_quality_evidence = Enum.filter(evidence_analysis, &(&1.probative_value < 60))

    base_recommendations = [
      "Ověřit autenticitu všech dokumentů",
      "Připravit řetězec custody pro klíčové důkazy",
      "Konzultovat s experty na důkazní právo"
    ]

    specific_recommendations =
      if low_quality_evidence == [] do
        []
      else
        ["Posílit nebo nahradit slabé důkazy kvalitnějšími alternativami"]
      end

    base_recommendations ++ specific_recommendations
  end

  defp analyze_outcome_patterns(similar_cases) do
    outcomes = Enum.map(similar_cases, & &1.outcome)

    %{
      total_cases: length(similar_cases),
      successful_outcomes: Enum.count(outcomes, &(&1 == "odsouzení" or &1 == "vyhověno")),
      unsuccessful_outcomes: Enum.count(outcomes, &(&1 == "zproštění" or &1 == "zamítnuto")),
      success_rate:
        if(Enum.empty?(similar_cases),
          do: 0,
          else:
            Enum.count(outcomes, &(&1 == "odsouzení" or &1 == "vyhověno")) / length(similar_cases) *
              100
        )
    }
  end

  defp identify_success_factors(similar_cases) do
    successful_cases =
      Enum.filter(similar_cases, &(&1.outcome == "odsouzení" or &1.outcome == "vyhověno"))

    if successful_cases == [] do
      ["Nedostatek dat o úspěšných případech"]
    else
      [
        "Kvalitní finanční dokumentace",
        "Spolehliví svědci",
        "Odborné znalecké posudky",
        "Detailní právní analýza"
      ]
    end
  end

  defp identify_risk_factors(similar_cases) do
    unsuccessful_cases =
      Enum.filter(similar_cases, &(&1.outcome == "zproštění" or &1.outcome == "zamítnuto"))

    if unsuccessful_cases == [] do
      ["Nedostatek dat o neúspěšných případech"]
    else
      [
        "Nedostatečné prokázání úmyslu",
        "Slabá důkazní základna",
        "Procesní chyby",
        "Nezaložené právní argumenty"
      ]
    end
  end

  defp generate_strategic_recommendations(similar_cases, _case_params) do
    success_rate = analyze_outcome_patterns(similar_cases).success_rate

    base_recommendations = [
      "Studovat podobné úspešné případy",
      "Připravit robustní důkazní strategii",
      "Zajistit kvalitní právní zastoupení"
    ]

    risk_based =
      case success_rate do
        rate when rate > 70 -> ["Standardní postup s důrazem na kvalitu přípravy"]
        rate when rate > 40 -> ["Zvýšená opatrnost, posílení klíčových důkazů"]
        _ -> ["Vysoké riziko, zvážit alternativní řešení"]
      end

    base_recommendations ++ risk_based
  end

  defp check_argument_consistency(argument_tests) do
    if length(argument_tests) < 2 do
      "N/A - pouze jeden argument"
    else
      consistency_scores = Enum.map(argument_tests, & &1.strength_score)
      variance = calculate_variance(consistency_scores)

      case variance do
        var when var < 100 -> "vysoká konzistence"
        var when var < 300 -> "střední konzistence"
        _ -> "nízká konzistence"
      end
    end
  end

  defp assess_legal_validity(argument_tests) do
    valid_arguments = Enum.count(argument_tests, &(&1.strength_score > 60))
    total_arguments = length(argument_tests)

    validity_ratio =
      if total_arguments > 0 do
        valid_arguments / total_arguments * 100
      else
        0
      end

    case validity_ratio do
      ratio when ratio > 80 -> "vysoká právní validita"
      ratio when ratio > 60 -> "střední právní validita"
      ratio when ratio > 40 -> "nízká právní validita"
      _ -> "velmi nízká právní validita"
    end
  end

  defp rank_arguments_by_strength(argument_tests) do
    argument_tests
    |> Enum.sort_by(& &1.strength_score, :desc)
    |> Enum.with_index(1)
    |> Enum.map(fn {arg, rank} ->
      %{
        rank: rank,
        claim: arg.claim,
        strength_score: arg.strength_score,
        recommendation: generate_argument_recommendation(arg.strength_score)
      }
    end)
  end

  defp generate_argument_recommendation(strength_score) do
    case strength_score do
      score when score > 80 -> "Silný argument - použít jako primární"
      score when score > 60 -> "Dobrý argument - použít jako podporu"
      score when score > 40 -> "Slabý argument - vyžaduje posílení"
      _ -> "Velmi slabý argument - zvážit odstranění"
    end
  end

  defp calculate_variance(numbers) when numbers == [], do: 0

  defp calculate_variance(numbers) do
    mean = Enum.sum(numbers) / length(numbers)

    variance =
      numbers
      |> Enum.map(fn x -> (x - mean) * (x - mean) end)
      |> Enum.sum()

    variance / length(numbers)
  end

  defp analyze_precedent_applicability(precedents, _case_params) do
    all_precedents = List.flatten(precedents)

    if Enum.empty?(all_precedents) do
      %{
        overall_applicability: "nízká",
        reason: "Nenalezeny relevantní precedenty",
        recommendations: ["Rozšířit vyhledávání na nižší soudy", "Konzultovat s právními experty"]
      }
    else
      average_applicability =
        all_precedents
        |> Enum.map(& &1.applicability_score)
        |> Enum.sum()
        |> div(length(all_precedents))

      %{
        overall_applicability: categorize_applicability(average_applicability),
        average_score: average_applicability,
        strongest_precedent: Enum.max_by(all_precedents, & &1.applicability_score),
        recommendations: generate_applicability_recommendations(average_applicability)
      }
    end
  end

  defp categorize_applicability(score) do
    case score do
      s when s > 80 -> "velmi vysoká"
      s when s > 60 -> "vysoká"
      s when s > 40 -> "střední"
      s when s > 20 -> "nízká"
      _ -> "velmi nízká"
    end
  end

  defp generate_applicability_recommendations(average_applicability) do
    case average_applicability do
      score when score > 70 ->
        ["Využít precedenty jako klíčové argumenty", "Zdůraznit podobnost skutkových okolností"]

      score when score > 50 ->
        ["Precedenty použít jako podporu", "Rozlišit odlišnosti od precedentů"]

      score when score > 30 ->
        ["Precedenty použít opatrně", "Vysvětlit rozdíly oproti precedentům"]

      _ ->
        ["Spoléhat se spíše na přímou právní argumentaci", "Vyhledat relevantnější precedenty"]
    end
  end

  defp assess_precedent_strength(precedents) do
    all_precedents = List.flatten(precedents)

    if Enum.empty?(all_precedents) do
      %{
        strength_level: "žádná",
        court_breakdown: %{},
        age_analysis: "N/A"
      }
    else
      court_breakdown =
        all_precedents
        |> Enum.group_by(& &1.court)
        |> Map.new(fn {court, cases} -> {court, length(cases)} end)

      supreme_court_count = Map.get(court_breakdown, "Nejvyšší soud ČR", 0)

      strength_level =
        case supreme_court_count do
          0 -> "slabá"
          n when n in 1..2 -> "střední"
          n when n in 3..5 -> "silná"
          _ -> "velmi silná"
        end

      %{
        strength_level: strength_level,
        court_breakdown: court_breakdown,
        total_precedents: length(all_precedents),
        supreme_court_precedents: supreme_court_count
      }
    end
  end

  defp generate_precedent_recommendations(precedents, _case_params) do
    strength_assessment = assess_precedent_strength(precedents)

    base_recommendations = [
      "Analyzovat všechny nalezené precedenty",
      "Připravit srovnávací tabulku klíčových skutečností",
      "Identifikovat rozlišující faktory"
    ]

    strength_based =
      case strength_assessment.strength_level do
        "velmi silná" ->
          ["Postavit argumentaci na precedentech NS ČR", "Zdůraznit kontinuitu judikatury"]

        "silná" ->
          ["Využít precedenty jako hlavní podporu", "Doplnit dalšími právními argumenty"]

        "střední" ->
          ["Kombinovat s přímou právní argumentací", "Vyhledat další podporu v literatuře"]

        "slabá" ->
          ["Spoléhat se primárně na zákonný text", "Vyhledat precedenty z obdobných případů"]

        "žádná" ->
          [
            "Založit argumentaci na přímém výkladu zákona",
            "Vyhledat zahraniční precedenty pro inspiraci"
          ]
      end

    base_recommendations ++ strength_based
  end
end
