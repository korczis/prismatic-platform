defmodule PrismaticCer.VettingCourtRulingTest do
  @moduledoc """
  Court rulings recorded in the Commercial Register ("ostatní skutečnosti") raise the vetting
  risk (GitLab #2142, item 5).

  The `:commercial_register` lookup answers `{:ok, details}` (`CommercialRegister.get_details/2`
  unchanged). Three detectors in `Vetting.calculate_risk/2` read that answer as a bare map:
  `Map.get/3` on the tuple raised BadMapError, a bare `rescue` logged it and answered false, so
  a recorded subsidy ban, public-contract ban or criminal ruling never reached the priority
  triggers. These tests feed the real lookup shape through `calculate_risk/2`.

  The tests that stood here called `Vetting.calculate_risk_factors/1` and
  `Vetting.calculate_risk_score/1`, which do not exist, so none of them could pass; the
  "defensive" tests next to them (`vetting_court_ruling_defensive_test.exs`) ran a copy of the
  detector written inside the test module, so no change to `Vetting` could fail them. Their
  malformed-data cases are kept below against `Vetting.commercial_register_other_facts/1`.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.Vetting
  alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

  @restriction "Court-imposed business restrictions detected"
  @public_funds "Prohibited from public contracts/subsidies"
  @criminal "Criminal court proceedings on record"
  @register_ruling "Court ruling recorded in Commercial Register"
  @court_reasons [@restriction, @public_funds, @criminal, @register_ruling]

  # Every lookup answered clean, in the shapes the lookups produce (as in
  # vetting_lookup_shapes_test.exs), with `register` as the Commercial Register answer.
  defp vetting_data(register) do
    %{
      insolvency: %{has_insolvency: false, proceedings: []},
      legal_status: %{active: true, in_liquidation: false},
      company_info: %{legal_form: %{code: "112", name: "Společnost s ručením omezeným"}},
      court_cases: Vetting.court_cases_from_result({:ok, []}),
      executions: Vetting.executions_from_result({:ok, []}),
      commercial_register: register,
      sanctions: %{
        has_sanctions_hit: false,
        confidence: :none,
        requires_review: false,
        errors: []
      },
      tax_compliance: %{is_unreliable_payer: false, status: :not_listed},
      beneficial_owners: %{verified: true, owners: []},
      financial_health: %{capital_adequate: true},
      subsidiaries: %{subsidiaries: [], total: 0},
      ubo_intelligence: {:ok, %{intelligence_available: false, hlidac_statu_consulted: false}}
    }
  end

  defp register_answer(other_facts) do
    {:ok, %{company_id: "1", company_name: "Test s.r.o.", other_facts: other_facts}}
  end

  defp risk(register) do
    assert {:ok, risk} = Vetting.calculate_risk(vetting_data(register), :comprehensive)
    risk
  end

  defp high_risk_reasons(risk), do: Enum.map(risk.priority_triggers.high_risk, & &1.reason)

  describe "calculate_risk/2 with the register answer {:ok, details}" do
    # #2142 review: the legal issue was listed only for an atom-keyed binary over 100 bytes,
    # so a short, string-keyed or list-valued ruling raised the score with no issue listed.
    test "a register ruling the trigger reads is listed as a legal issue, in every shape" do
      short = "Krajsky soud rozhodl o zakazu dotaci na 10 let"

      for register <- [
            register_answer(short),
            {:ok, %{"company_id" => "1", "other_facts" => short}},
            register_answer(["Zápis změny sídla", short])
          ] do
        risk = risk(register)
        assert @register_ruling in high_risk_reasons(risk), inspect(register)
        assert Enum.any?(risk.legal_issues, &(&1.type == :court_ruling)), inspect(register)
      end

      # Every register trigger that raises the score lists its issue.
      for {text, type} <- [
            {"Soud zakázal činnost společnosti", :court_restriction},
            {"Společnost nemůže přijímat dotace ze státního rozpočtu", :public_funds_ban},
            {"Probíhá trestní řízení s jednatelem společnosti", :criminal_ruling}
          ] do
        assert Enum.any?(risk(register_answer(text)).legal_issues, &(&1.type == type)), text
      end

      # Positive control: clean text lists no register issue.
      clean = risk(register_answer("Zápis změny sídla společnosti"))

      refute Enum.any?(
               clean.legal_issues,
               &(&1.type in [
                   :court_ruling,
                   :court_restriction,
                   :public_funds_ban,
                   :criminal_ruling
                 ])
             )
    end

    test "a court-imposed subsidy ban is a court-imposed restriction" do
      risk = risk(register_answer("Krajský soud v Ostravě rozhodl o zákazu dotací na 10 let"))

      assert @restriction in high_risk_reasons(risk)
      assert risk.score >= 0.70
    end

    test "a ban on receiving subsidies is a public-funds prohibition" do
      risk = risk(register_answer("Společnost nemůže přijímat dotace ze státního rozpočtu"))

      assert @public_funds in high_risk_reasons(risk)
      assert risk.score >= 0.75
    end

    test "criminal proceedings are a criminal court ruling" do
      risk = risk(register_answer("Probíhá trestní řízení s jednatelem společnosti"))

      reasons = high_risk_reasons(risk)
      assert @criminal in reasons
      # The fourth detector (it always read the tuple) does not know this wording, so before
      # the fix nothing raised the risk at all.
      refute @register_ruling in reasons
      assert risk.score >= 0.78
    end

    test "the HOPAX ruling (10-year ban on subsidies and public contracts) raises both" do
      risk =
        risk(
          register_answer(
            "Krajský soud v Ostravě rozhodnutím č.j. 14 To 123/2024 uložil zákaz přijímání " <>
              "dotací, investičních pobídek a veřejných zakázek na dobu 10 let (2024-2034)."
          )
        )

      reasons = high_risk_reasons(risk)
      assert @restriction in reasons
      assert @public_funds in reasons
      refute risk.compliant
    end

    test "positive control: a register text without a ruling raises nothing and is clean" do
      risk =
        risk(
          register_answer("Společnost byla založena v roce 2020. Předmět podnikání: software.")
        )

      assert Enum.filter(high_risk_reasons(risk), &(&1 in @court_reasons)) == []
      assert risk.sources_not_checked == []
      assert risk.compliant
    end
  end

  describe "the court of registration is not a ruling" do
    # Every extract names the court that keeps the register ("vedeného Krajským soudem v
    # Ostravě"), and CommercialRegister.extract_other_facts/1 can carry that header into
    # other_facts. A court's name with no ruling must raise nothing.
    @or_justice Path.expand("../../../prismatic/test/fixtures/or_justice", __DIR__)

    test "a regional court named in the extract header raises no court trigger" do
      for text <- [
            "z obchodního rejstříku, vedeného Krajským soudem v Ostravě oddíl C, vložka 1234",
            "z obchodniho rejstriku, vedeneho Krajskym soudem v Brne oddil B, vlozka 77",
            "vedeného Krajským soudem v Brně oddíl C, vložka 9. Valná hromada rozhodla o " <>
              "zvýšení základního kapitálu.",
            # The header and ordinary register content after it.
            "vedeného Krajským soudem v Ostravě oddíl C, vložka 1234 | Jednatel je vázán " <>
              "zákazem konkurence podle § 199 zákona o obchodních korporacích.",
            "vedeneho Krajskym soudem v Ostrave | Valna hromada rozhodla o zakazu konkurence " <>
              "jednatelu.",
            "Výpis z trestního rejstříku jednatele byl doložen. Řízení společnosti vykonávají " <>
              "jednatelé samostatně; rozhodnutí valné hromady ze dne 1. 2. 2020."
          ] do
        risk = risk(register_answer(text))

        assert Enum.filter(high_risk_reasons(risk), &(&1 in @court_reasons)) == [], text
        assert risk.compliant, text
      end
    end

    # #2142 review: a court named as "soudem"/"soudu" (instrumental, genitive, passive) or
    # far from the verb behind file marks and a legal-force clause is still a ruling. Only
    # the clause naming the court that keeps the register is no court act.
    test "rulings with the court in another case form or far from the verb are found" do
      long_marks =
        "Krajský soud v Ostravě rozhodnutím č.j. 14 To 123/2024 ze dne 1.1.2024, které " <>
          "nabylo právní moci dne 5.2.2024, uložil zákaz činnosti"

      genitive =
        "Rozsudkem Krajského soudu v Brně ze dne 3.3.2023, č.j. 46 T 7/2022, který nabyl " <>
          "právní moci dne 1.6.2023, bylo rozhodnuto o zákazu činnosti"

      long_ruling =
        "Soud v Ostravě usnesením sp. zn. 14 Cm 123/2024 ze dne 1.1.2024, které nabylo " <>
          "právní moci dne 5.2.2024, rozhodl o jmenování likvidátora"

      for {text, reason} <- [
            {long_marks, @restriction},
            {genitive, @restriction},
            {"Zákaz činnosti uložený soudem na dobu 5 let", @restriction},
            {"Soudem uložen zákaz plnění veřejných zakázek", @restriction},
            {"Zakaz cinnosti ulozeny soudem na dobu 5 let", @restriction},
            {"Krajským soudem v Ostravě bylo rozhodnuto o zrušení společnosti", @register_ruling},
            {long_ruling, @register_ruling},
            {"Řízení vedené u Krajského soudu v Ostravě pod sp. zn. 14 To 123/2024 skončilo " <>
               "zákazem činnosti", @restriction},
            # A court act recorded in the register ("zapsáno"), not the register's own court.
            {"Zapsáno rozhodnutí soudu v Brně o zákazu činnosti", @restriction},
            {"Zapsáno usnesení Krajského soudu v Ostravě o zákazu činnosti", @restriction},
            {"Zapsán rozsudek Městského soudu v Praze, kterým byl uložen zákaz činnosti",
             @restriction},
            {"Spis To 123 vedený u Krajského soudu v Ostravě skončil zákazem činnosti",
             @restriction},
            # An abbreviation before a capital letter does not end the sentence.
            {"Soud uložil společnosti XY s.r.o. Praha zákaz činnosti", @restriction},
            {"Krajský soud v Ostravě, předseda senátu JUDr. Jan Novák, uložil zákaz činnosti",
             @restriction},
            {"Soud ve věci Ing. Petr Malý rozhodl o vyloučení společníka", @register_ruling}
          ] do
        assert reason in high_risk_reasons(risk(register_answer(text))), text
      end
    end

    # #2142 review: a window step that could match a period two ways backtracked
    # exponentially on text dense with abbreviations and dates.
    test "a text dense with periods is read in linear time, rulings and near-misses alike" do
      dense = "Soud " <> String.duplicate("a.b.c.d.e.f.g. ", 12)

      # A near-miss ("zákazník") hit PCRE's match limit after seconds and read as no match.
      {near_micros, near_miss} = :timer.tc(fn -> risk(register_answer(dense <> "zákazník")) end)
      refute @restriction in high_risk_reasons(near_miss)
      assert near_micros < 1_000_000, "near-miss took #{div(near_micros, 1000)} ms"

      # The same text naming a ban is a restriction (the match limit made it read as clean).
      {micros, ruling} = :timer.tc(fn -> risk(register_answer(dense <> "zákaz činnosti")) end)
      assert @restriction in high_risk_reasons(ruling)
      assert micros < 1_000_000, "ruling took #{div(micros, 1000)} ms"
    end

    test "the clause naming the register court is no ruling, in any case form" do
      for text <- [
            "Zapsáno v obchodním rejstříku vedeném Krajským soudem v Ostravě. Zákaz " <>
              "konkurence jednatele dle společenské smlouvy.",
            "Společnost vedená u Městského soudu v Praze; jednatelům uložen zákaz konkurence",
            "Zapsáno u soudu v Brně, zákaz konkurence jednatele",
            "C 403900 vedená u Městského soudu v Praze; společníkům uložen zákaz konkurence",
            "Soud zapsal změnu. Jediný společník rozhodl o zvýšení základního kapitálu.",
            "Soud zapsal změnu sídla; jednatel rozhodl o zřízení pobočky",
            "Soud zapsal změnu stanov; jediný akcionář rozhodl o rozdělení zisku",
            "Soud zapsal změnu; představenstvo rozhodl o svolání valné hromady",
            "Soud zapsal změnu; dozorčí rada rozhodl o odvolání člena",
            # A window never crosses a sentence; a contractual ban is no court act.
            "Soud zapsal změnu společenské smlouvy. Zákaz zcizení nebo zatížení podílu bez " <>
              "souhlasu valné hromady.",
            "Soud zapsal změnu sídla. Valná hromada schválila zákaz výplaty podílu na zisku.",
            "Soud zapsal změnu. Likvidátor rozhodl o prodeji majetku společnosti.",
            "Soud zapsal změnu. Bylo rozhodnuto o zvýšení základního kapitálu.",
            "Zákaz převodu podílu bez souhlasu společníků zapsal soud v Brně",
            # A contractual ban with a term, and a ban on deposits, are no court ruling.
            "Jednatel má po dobu 5 let zákaz konkurence",
            "Na 3 roky platí zákaz převodu podílu; 10 let zákaz zcizení nemovitosti",
            "Společnosti byl uložen zákaz přijímat vklady od veřejnosti",
            "zapsana v obchodnim rejstriku vedenem Krajskym soudem v Ostrave, valna hromada " <>
              "rozhodla o zakazu konkurence"
          ] do
        reasons = high_risk_reasons(risk(register_answer(text)))
        refute @restriction in reasons, text
        refute @register_ruling in reasons, text
      end
    end

    test "rulings are still found: no diacritics, file marks between court and verb" do
      for {text, reason} <- [
            {"Spolecnost nemuze prijimat dotace ze statniho rozpoctu", @public_funds},
            {"Probiha trestni rizeni s jednatelem spolecnosti", @criminal},
            {"Krajský soud v Ostravě, č.j. 14 To 123/2024, rozhodl o zákazu činnosti",
             @restriction},
            {"Krajský soud v Ostravě sp. zn. 14 To 123/2024 rozhodl o pokutě", @register_ruling},
            {"Rozhodnutí krajského soudu o omezení činnosti společnosti", @restriction},
            {"Jednatel byl odsouzen k podmíněnému trestu za trestný čin podvodu", @criminal},
            {"Jednatel byl odsouzen k trestu odnětí svobody", @criminal},
            {"Společnost byla vyloučena z veřejných zakázek", @public_funds},
            {"Společnost se nemůže účastnit veřejných zakázek do roku 2030", @public_funds},
            {"Uložen zákaz čerpání dotací z rozpočtu EU", @public_funds},
            {"Společnosti bylo zakázáno čerpání dotací na 5 let", @public_funds},
            {"Soud zakázal čerpat dotace ze státního rozpočtu", @public_funds},
            {"Na 10 let zákaz přijímání dotací", @register_ruling},
            {"The regional court imposed a ban on the company", @restriction},
            {"Company prohibited from receiving public funds", @public_funds},
            {"Criminal court proceedings against the director", @criminal}
          ] do
        assert reason in high_risk_reasons(risk(register_answer(text))), text
      end
    end

    test "a court and a public contract, or criminal activity, are not a ruling" do
      contract = risk(register_answer("Krajský soud přezkoumal veřejnou zakázku č. 12/2024"))
      refute @restriction in high_risk_reasons(contract)

      contract_plural = risk(register_answer("Krajsky soud vedl spor o verejnych zakazek"))
      refute @restriction in high_risk_reasons(contract_plural)

      activity = risk(register_answer("Trestní činnost společnosti nebyla zjištěna"))
      refute @criminal in high_risk_reasons(activity)

      customer = risk(register_answer("Soud zapsal změnu; zákazníkem je veřejný sektor"))
      refute @restriction in high_risk_reasons(customer)
    end

    test "a general meeting's decision is not a court ruling" do
      meeting = risk(register_answer("Soud zapsal, že valná hromada rozhodla o rozdělení zisku"))
      refute @register_ruling in high_risk_reasons(meeting)
    end

    test "list items are separate blocks: a court and a ban in two items are not a ruling" do
      items =
        risk(register_answer(["Zapsáno u soudu v Brně, soud", "zákaz konkurence jednatele"]))

      refute @restriction in high_risk_reasons(items)
    end

    test "invalid UTF-8 in the scraped text is read, never raised on" do
      text = "Krajský soud rozhodl o zákazu dotací " <> <<0xFF, 0xFE>>
      data = %{commercial_register: register_answer(text)}

      assert String.valid?(Vetting.commercial_register_other_facts(data))
      assert @restriction in high_risk_reasons(risk(register_answer(text)))
    end

    test "a real extract kept by Krajský soud v Ostravě raises no court trigger" do
      html =
        @or_justice
        |> Path.join("extract_platny_1239464.html")
        |> File.read!()
        |> String.replace("Městským soudem v Praze", "Krajským soudem v Ostravě")

      assert {:ok, details} = CommercialRegister.parse_company_details(html, "1239464")
      # The header reaches other_facts, so this test reads what the detectors read.
      assert details.other_facts =~ "Krajským soudem v Ostravě"

      risk = risk({:ok, details})

      assert Enum.filter(high_risk_reasons(risk), &(&1 in @court_reasons)) == []
      assert risk.compliant
    end
  end

  describe "calculate_risk/2 with an unread or bare register" do
    test "an unread register is not checked and no detector reads it as clean text" do
      unread = vetting_data({:error, :timeout})
      absent = Map.delete(vetting_data(nil), :commercial_register)

      for data <- [unread, absent] do
        assert {:ok, risk} = Vetting.calculate_risk(data, :comprehensive)

        assert :commercial_register in risk.sources_not_checked
        assert risk.review_required
        refute risk.compliant
        assert Enum.filter(high_risk_reasons(risk), &(&1 in @court_reasons)) == []
      end
    end

    test "a bare details map is still read" do
      risk = risk(%{other_facts: "Krajsky soud rozhodl o zakazu dotaci na 10 let"})

      assert @restriction in high_risk_reasons(risk)
    end
  end

  describe "commercial_register_other_facts/1" do
    test "reads the text of the {:ok, details} answer, atom or string key" do
      answer = %{commercial_register: register_answer("soud zakaz")}
      assert Vetting.commercial_register_other_facts(answer) == "soud zakaz"

      assert Vetting.commercial_register_other_facts(%{
               commercial_register: {:ok, %{"other_facts" => "Krajský soud rozhodl o zákazu"}}
             }) == "Krajský soud rozhodl o zákazu"
    end

    test "malformed text is rendered as text, never raised on" do
      cases = [
        {["item1", "soud zakaz"], "item1 | soud zakaz"},
        {["trestní řízení", 42, :x], "trestní řízení | 42 | :x"},
        {12_345, "12345"},
        {:some_atom, ":some_atom"},
        {%{nested: "data"}, ~s(%{nested: "data"})},
        {nil, ""},
        {"", ""}
      ]

      for {other_facts, text} <- cases do
        data = %{commercial_register: register_answer(other_facts)}
        assert Vetting.commercial_register_other_facts(data) == text
      end
    end

    test "an unread, absent or empty register has no text" do
      for data <- [
            %{commercial_register: {:error, :timeout}},
            %{commercial_register: nil},
            %{commercial_register: {:ok, %{}}},
            %{}
          ] do
        assert Vetting.commercial_register_other_facts(data) == ""
      end
    end
  end
end
