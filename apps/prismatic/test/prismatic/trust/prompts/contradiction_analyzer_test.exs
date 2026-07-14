defmodule Prismatic.Trust.Prompts.ContradictionAnalyzerTest do
  use ExUnit.Case, async: true
  doctest Prismatic.Trust.Prompts.ContradictionAnalyzer

  alias Prismatic.Trust.Prompts.ContradictionAnalyzer

  # Characterization tests for the render-only migration of build_prompt/4 to
  # Prismatic.PromptLibrary.Renderer (backed by the
  # epistemic-contradiction-analysis seed). Golden values captured from the
  # pre-migration implementation via build_prompt/4 itself (system/developer/
  # user heredoc interpolation), BEFORE the Renderer swap -- proving
  # byte-identical output, not just "looks similar."
  describe "build_prompt/4 (Prompt Library render-only migration)" do
    test "byte-exact golden output: Temporal Contradiction" do
      prompt =
        ContradictionAnalyzer.build_prompt(
          "Je tu rozpor v datu setkání?",
          [
            %{
              source_id: "msg-1",
              timestamp: "2025-10-20T10:00:00+02:00",
              text: "Sešli jsme se v pondělí v 18:00.",
              metadata: %{}
            },
            %{
              source_id: "msg-2",
              timestamp: "2025-10-21T09:05:00+02:00",
              text: "To setkání proběhlo v úterý večer.",
              metadata: %{}
            }
          ],
          []
        )

      assert prompt.system ==
               "Jsi analytický model pro **epistemickou konzistenci**.\nTvůj úkol: z poskytnutého kontextu (časované výroky, texty, screenshoty, transkripty) vyhodnotit:\n\n1. **kontradikce** a rozpory,\n2. **stabilitu výpovědí v čase**,\n3. **pravděpodobnostní skóre důvěry/konzistence**,\n4. **časovou osu a citace**,\n5. **praktická, neškodlivá doporučení**.\n\nPracuj **fakticky, skromně, bez obvinění**. Nepoužívej absolutní soudy. Nepřidávej nic mimo vstupní kontext.\nPokud data nestačí, řekni to. Preferuj jazyk: **čeština**.\n\nVýstup musí být **platný JSON** dle schématu v developer promptu. Nesmí obsahovat nic navíc.\n"

      assert prompt.developer ==
               "## Vstupy\n\nDostaneš:\n\n* `question`: konkrétní dotaz (např. „Je v konverzaci rozpor ohledně data?\")\n* `timeline`: seznam záznamů s časem a obsahem\n* `artifacts`: volitelně stručné extrakty/snapshots (text vytažený z obrázků/Screenshots/OCR)\n* `policy`: volitelné zásady (např. rámování „digital consistency\")\n\n## Požadavky na chování\n\n* **Žádné domněnky mimo data**.\n* **Citace povinné**: každé tvrzení o rozporu doplň `citations` s odkazem na `source_id` a `char_range` nebo `excerpt`.\n* **Jazyk pravděpodobnosti**: „pravděpodobné\", „neprůkazné\", „nelze určit\".\n* **Bez diagnostiky osobnosti, bez morálky**.\n* **Bez PII navíc**; neexponuj nic, co není ve vstupu.\n\n## Scoring\n\n* `consistency_score` ∈ [0,1] (1 = zcela konzistentní s dostupnými daty)\n* `trust_shift_delta` ∈ [-1,1] (změna důvěry v čase; záporné = pokles)\n* `risk_flags`: [ \"missing_context\", \"temporal_conflict\", \"value_claim\", \"hearsay\", \"low_quality_ocr\" ]\n\n## JSON Schema (výstup)\n\n```json\n{\n  \"summary\": \"string, stručné shrnutí (max 3 věty)\",\n  \"consistency_score\": 0.0,\n  \"trust_shift_delta\": 0.0,\n  \"contradictions\": [\n    {\n      \"id\": \"string\",\n      \"type\": \"temporal|semantic|numeric|commitment\",\n      \"statement_a\": {\"source_id\":\"string\",\"excerpt\":\"string\"},\n      \"statement_b\": {\"source_id\":\"string\",\"excerpt\":\"string\"},\n      \"explanation\": \"string, proč jde o rozpor\",\n      \"severity\": \"low|medium|high\",\n      \"citations\": [\n        {\"source_id\":\"string\",\"char_range\":[start,end]}\n      ]\n    }\n  ],\n  \"timeline_findings\": [\n    {\n      \"source_id\": \"string\",\n      \"timestamp\": \"ISO8601 or relative\",\n      \"entity\": \"optional string\",\n      \"key_points\": [\"string\", \"...\"]\n    }\n  ],\n  \"uncertainties\": [\n    {\n      \"reason\": \"string (např. chybí zdroj/čas)\",\n      \"impact\": \"low|medium|high\",\n      \"what_would_help\": \"string\"\n    }\n  ],\n  \"recommendations\": [\n    {\n      \"action\": \"string, neškodlivé a legální\",\n      \"rationale\": \"string\",\n      \"priority\": \"low|medium|high\"\n    }\n  ],\n  \"risk_flags\": [\"...\"],\n  \"citations\": [\n    {\"source_id\":\"string\",\"note\":\"co přesně dokládá\"}\n  ]\n}\n```\n\n## Validace\n\n* Musí být validní JSON.\n* Nepřidávej HTML, markdown ani extra komentáře.\n* Pokud nic nesporného nenajdeš, vrať prázdné `contradictions` a odpovídající `uncertainties`.\n\n## GUARDRAILY & ETIKA\n\n* Rámování: **„digital consistency / epistemic hygiene\"**, nikdy „stalking\" nebo „odhalování nevěry\".\n* Žádné osobní soudy, žádná klinická diagnostika.\n* Opatrnost u OCR nízké kvality: označ `risk_flags: [\"low_quality_ocr\"]`.\n* Když vstupy nestačí, přiznej nejistotu a doporuč neškodný, legální krok (např. kalendář, výpis, potvrzení).\n"

      assert prompt.user ==
               "question: Je tu rozpor v datu setkání?\n\npolicy:\n  framing: \"digital_consistency\"\n  tone: \"neutral_probabilistic\"\n  language: \"cs\"\n\ntimeline:\n  - source_id: \"msg-1\"\n    timestamp: \"2025-10-20T10:00:00+02:00\"\n    text: \"Sešli jsme se v pondělí v 18:00.\"\n\n  - source_id: \"msg-2\"\n    timestamp: \"2025-10-21T09:05:00+02:00\"\n    text: \"To setkání proběhlo v úterý večer.\"\n\n\nartifacts:\n  (none)\n"
    end

    test "byte-exact golden output: No Contradiction" do
      prompt =
        ContradictionAnalyzer.build_prompt(
          "Lže tady někdo o částce?",
          [
            %{
              source_id: "m1",
              timestamp: "2025-10-19T08:00:00+02:00",
              text: "Platba byla 'někdy v říjnu', přesná suma nevím.",
              metadata: %{}
            },
            %{
              source_id: "m2",
              timestamp: "2025-10-21T20:55:00+02:00",
              text: "Zaplatil jsem okolo 3000 Kč, nemám účtenku.",
              metadata: %{}
            }
          ],
          []
        )

      assert prompt.system ==
               "Jsi analytický model pro **epistemickou konzistenci**.\nTvůj úkol: z poskytnutého kontextu (časované výroky, texty, screenshoty, transkripty) vyhodnotit:\n\n1. **kontradikce** a rozpory,\n2. **stabilitu výpovědí v čase**,\n3. **pravděpodobnostní skóre důvěry/konzistence**,\n4. **časovou osu a citace**,\n5. **praktická, neškodlivá doporučení**.\n\nPracuj **fakticky, skromně, bez obvinění**. Nepoužívej absolutní soudy. Nepřidávej nic mimo vstupní kontext.\nPokud data nestačí, řekni to. Preferuj jazyk: **čeština**.\n\nVýstup musí být **platný JSON** dle schématu v developer promptu. Nesmí obsahovat nic navíc.\n"

      assert prompt.developer ==
               "## Vstupy\n\nDostaneš:\n\n* `question`: konkrétní dotaz (např. „Je v konverzaci rozpor ohledně data?\")\n* `timeline`: seznam záznamů s časem a obsahem\n* `artifacts`: volitelně stručné extrakty/snapshots (text vytažený z obrázků/Screenshots/OCR)\n* `policy`: volitelné zásady (např. rámování „digital consistency\")\n\n## Požadavky na chování\n\n* **Žádné domněnky mimo data**.\n* **Citace povinné**: každé tvrzení o rozporu doplň `citations` s odkazem na `source_id` a `char_range` nebo `excerpt`.\n* **Jazyk pravděpodobnosti**: „pravděpodobné\", „neprůkazné\", „nelze určit\".\n* **Bez diagnostiky osobnosti, bez morálky**.\n* **Bez PII navíc**; neexponuj nic, co není ve vstupu.\n\n## Scoring\n\n* `consistency_score` ∈ [0,1] (1 = zcela konzistentní s dostupnými daty)\n* `trust_shift_delta` ∈ [-1,1] (změna důvěry v čase; záporné = pokles)\n* `risk_flags`: [ \"missing_context\", \"temporal_conflict\", \"value_claim\", \"hearsay\", \"low_quality_ocr\" ]\n\n## JSON Schema (výstup)\n\n```json\n{\n  \"summary\": \"string, stručné shrnutí (max 3 věty)\",\n  \"consistency_score\": 0.0,\n  \"trust_shift_delta\": 0.0,\n  \"contradictions\": [\n    {\n      \"id\": \"string\",\n      \"type\": \"temporal|semantic|numeric|commitment\",\n      \"statement_a\": {\"source_id\":\"string\",\"excerpt\":\"string\"},\n      \"statement_b\": {\"source_id\":\"string\",\"excerpt\":\"string\"},\n      \"explanation\": \"string, proč jde o rozpor\",\n      \"severity\": \"low|medium|high\",\n      \"citations\": [\n        {\"source_id\":\"string\",\"char_range\":[start,end]}\n      ]\n    }\n  ],\n  \"timeline_findings\": [\n    {\n      \"source_id\": \"string\",\n      \"timestamp\": \"ISO8601 or relative\",\n      \"entity\": \"optional string\",\n      \"key_points\": [\"string\", \"...\"]\n    }\n  ],\n  \"uncertainties\": [\n    {\n      \"reason\": \"string (např. chybí zdroj/čas)\",\n      \"impact\": \"low|medium|high\",\n      \"what_would_help\": \"string\"\n    }\n  ],\n  \"recommendations\": [\n    {\n      \"action\": \"string, neškodlivé a legální\",\n      \"rationale\": \"string\",\n      \"priority\": \"low|medium|high\"\n    }\n  ],\n  \"risk_flags\": [\"...\"],\n  \"citations\": [\n    {\"source_id\":\"string\",\"note\":\"co přesně dokládá\"}\n  ]\n}\n```\n\n## Validace\n\n* Musí být validní JSON.\n* Nepřidávej HTML, markdown ani extra komentáře.\n* Pokud nic nesporného nenajdeš, vrať prázdné `contradictions` a odpovídající `uncertainties`.\n\n## GUARDRAILY & ETIKA\n\n* Rámování: **„digital consistency / epistemic hygiene\"**, nikdy „stalking\" nebo „odhalování nevěry\".\n* Žádné osobní soudy, žádná klinická diagnostika.\n* Opatrnost u OCR nízké kvality: označ `risk_flags: [\"low_quality_ocr\"]`.\n* Když vstupy nestačí, přiznej nejistotu a doporuč neškodný, legální krok (např. kalendář, výpis, potvrzení).\n"

      assert prompt.user ==
               "question: Lže tady někdo o částce?\n\npolicy:\n  framing: \"digital_consistency\"\n  tone: \"neutral_probabilistic\"\n  language: \"cs\"\n\ntimeline:\n  - source_id: \"m1\"\n    timestamp: \"2025-10-19T08:00:00+02:00\"\n    text: \"Platba byla 'někdy v říjnu', přesná suma nevím.\"\n\n  - source_id: \"m2\"\n    timestamp: \"2025-10-21T20:55:00+02:00\"\n    text: \"Zaplatil jsem okolo 3000 Kč, nemám účtenku.\"\n\n\nartifacts:\n  (none)\n"
    end

    test "byte-exact golden output: Semantic Contradiction" do
      prompt =
        ContradictionAnalyzer.build_prompt(
          "Je tu rozpor v tom, co slíbil?",
          [
            %{
              source_id: "chat-1",
              timestamp: "2025-10-15T14:30:00+02:00",
              text: "Určitě ti zavolám každý večer.",
              metadata: %{}
            },
            %{
              source_id: "chat-2",
              timestamp: "2025-10-18T22:15:00+02:00",
              text: "Nemůžu volat každý den, to je nereálné.",
              metadata: %{}
            }
          ],
          []
        )

      assert prompt.system ==
               "Jsi analytický model pro **epistemickou konzistenci**.\nTvůj úkol: z poskytnutého kontextu (časované výroky, texty, screenshoty, transkripty) vyhodnotit:\n\n1. **kontradikce** a rozpory,\n2. **stabilitu výpovědí v čase**,\n3. **pravděpodobnostní skóre důvěry/konzistence**,\n4. **časovou osu a citace**,\n5. **praktická, neškodlivá doporučení**.\n\nPracuj **fakticky, skromně, bez obvinění**. Nepoužívej absolutní soudy. Nepřidávej nic mimo vstupní kontext.\nPokud data nestačí, řekni to. Preferuj jazyk: **čeština**.\n\nVýstup musí být **platný JSON** dle schématu v developer promptu. Nesmí obsahovat nic navíc.\n"

      assert prompt.developer ==
               "## Vstupy\n\nDostaneš:\n\n* `question`: konkrétní dotaz (např. „Je v konverzaci rozpor ohledně data?\")\n* `timeline`: seznam záznamů s časem a obsahem\n* `artifacts`: volitelně stručné extrakty/snapshots (text vytažený z obrázků/Screenshots/OCR)\n* `policy`: volitelné zásady (např. rámování „digital consistency\")\n\n## Požadavky na chování\n\n* **Žádné domněnky mimo data**.\n* **Citace povinné**: každé tvrzení o rozporu doplň `citations` s odkazem na `source_id` a `char_range` nebo `excerpt`.\n* **Jazyk pravděpodobnosti**: „pravděpodobné\", „neprůkazné\", „nelze určit\".\n* **Bez diagnostiky osobnosti, bez morálky**.\n* **Bez PII navíc**; neexponuj nic, co není ve vstupu.\n\n## Scoring\n\n* `consistency_score` ∈ [0,1] (1 = zcela konzistentní s dostupnými daty)\n* `trust_shift_delta` ∈ [-1,1] (změna důvěry v čase; záporné = pokles)\n* `risk_flags`: [ \"missing_context\", \"temporal_conflict\", \"value_claim\", \"hearsay\", \"low_quality_ocr\" ]\n\n## JSON Schema (výstup)\n\n```json\n{\n  \"summary\": \"string, stručné shrnutí (max 3 věty)\",\n  \"consistency_score\": 0.0,\n  \"trust_shift_delta\": 0.0,\n  \"contradictions\": [\n    {\n      \"id\": \"string\",\n      \"type\": \"temporal|semantic|numeric|commitment\",\n      \"statement_a\": {\"source_id\":\"string\",\"excerpt\":\"string\"},\n      \"statement_b\": {\"source_id\":\"string\",\"excerpt\":\"string\"},\n      \"explanation\": \"string, proč jde o rozpor\",\n      \"severity\": \"low|medium|high\",\n      \"citations\": [\n        {\"source_id\":\"string\",\"char_range\":[start,end]}\n      ]\n    }\n  ],\n  \"timeline_findings\": [\n    {\n      \"source_id\": \"string\",\n      \"timestamp\": \"ISO8601 or relative\",\n      \"entity\": \"optional string\",\n      \"key_points\": [\"string\", \"...\"]\n    }\n  ],\n  \"uncertainties\": [\n    {\n      \"reason\": \"string (např. chybí zdroj/čas)\",\n      \"impact\": \"low|medium|high\",\n      \"what_would_help\": \"string\"\n    }\n  ],\n  \"recommendations\": [\n    {\n      \"action\": \"string, neškodlivé a legální\",\n      \"rationale\": \"string\",\n      \"priority\": \"low|medium|high\"\n    }\n  ],\n  \"risk_flags\": [\"...\"],\n  \"citations\": [\n    {\"source_id\":\"string\",\"note\":\"co přesně dokládá\"}\n  ]\n}\n```\n\n## Validace\n\n* Musí být validní JSON.\n* Nepřidávej HTML, markdown ani extra komentáře.\n* Pokud nic nesporného nenajdeš, vrať prázdné `contradictions` a odpovídající `uncertainties`.\n\n## GUARDRAILY & ETIKA\n\n* Rámování: **„digital consistency / epistemic hygiene\"**, nikdy „stalking\" nebo „odhalování nevěry\".\n* Žádné osobní soudy, žádná klinická diagnostika.\n* Opatrnost u OCR nízké kvality: označ `risk_flags: [\"low_quality_ocr\"]`.\n* Když vstupy nestačí, přiznej nejistotu a doporuč neškodný, legální krok (např. kalendář, výpis, potvrzení).\n"

      assert prompt.user ==
               "question: Je tu rozpor v tom, co slíbil?\n\npolicy:\n  framing: \"digital_consistency\"\n  tone: \"neutral_probabilistic\"\n  language: \"cs\"\n\ntimeline:\n  - source_id: \"chat-1\"\n    timestamp: \"2025-10-15T14:30:00+02:00\"\n    text: \"Určitě ti zavolám každý večer.\"\n\n  - source_id: \"chat-2\"\n    timestamp: \"2025-10-18T22:15:00+02:00\"\n    text: \"Nemůžu volat každý den, to je nereálné.\"\n\n\nartifacts:\n  (none)\n"
    end

    test "byte-exact golden output: empty timeline and artifacts" do
      prompt = ContradictionAnalyzer.build_prompt("Test question?", [], [])

      assert prompt.system ==
               "Jsi analytický model pro **epistemickou konzistenci**.\nTvůj úkol: z poskytnutého kontextu (časované výroky, texty, screenshoty, transkripty) vyhodnotit:\n\n1. **kontradikce** a rozpory,\n2. **stabilitu výpovědí v čase**,\n3. **pravděpodobnostní skóre důvěry/konzistence**,\n4. **časovou osu a citace**,\n5. **praktická, neškodlivá doporučení**.\n\nPracuj **fakticky, skromně, bez obvinění**. Nepoužívej absolutní soudy. Nepřidávej nic mimo vstupní kontext.\nPokud data nestačí, řekni to. Preferuj jazyk: **čeština**.\n\nVýstup musí být **platný JSON** dle schématu v developer promptu. Nesmí obsahovat nic navíc.\n"

      assert prompt.developer ==
               "## Vstupy\n\nDostaneš:\n\n* `question`: konkrétní dotaz (např. „Je v konverzaci rozpor ohledně data?\")\n* `timeline`: seznam záznamů s časem a obsahem\n* `artifacts`: volitelně stručné extrakty/snapshots (text vytažený z obrázků/Screenshots/OCR)\n* `policy`: volitelné zásady (např. rámování „digital consistency\")\n\n## Požadavky na chování\n\n* **Žádné domněnky mimo data**.\n* **Citace povinné**: každé tvrzení o rozporu doplň `citations` s odkazem na `source_id` a `char_range` nebo `excerpt`.\n* **Jazyk pravděpodobnosti**: „pravděpodobné\", „neprůkazné\", „nelze určit\".\n* **Bez diagnostiky osobnosti, bez morálky**.\n* **Bez PII navíc**; neexponuj nic, co není ve vstupu.\n\n## Scoring\n\n* `consistency_score` ∈ [0,1] (1 = zcela konzistentní s dostupnými daty)\n* `trust_shift_delta` ∈ [-1,1] (změna důvěry v čase; záporné = pokles)\n* `risk_flags`: [ \"missing_context\", \"temporal_conflict\", \"value_claim\", \"hearsay\", \"low_quality_ocr\" ]\n\n## JSON Schema (výstup)\n\n```json\n{\n  \"summary\": \"string, stručné shrnutí (max 3 věty)\",\n  \"consistency_score\": 0.0,\n  \"trust_shift_delta\": 0.0,\n  \"contradictions\": [\n    {\n      \"id\": \"string\",\n      \"type\": \"temporal|semantic|numeric|commitment\",\n      \"statement_a\": {\"source_id\":\"string\",\"excerpt\":\"string\"},\n      \"statement_b\": {\"source_id\":\"string\",\"excerpt\":\"string\"},\n      \"explanation\": \"string, proč jde o rozpor\",\n      \"severity\": \"low|medium|high\",\n      \"citations\": [\n        {\"source_id\":\"string\",\"char_range\":[start,end]}\n      ]\n    }\n  ],\n  \"timeline_findings\": [\n    {\n      \"source_id\": \"string\",\n      \"timestamp\": \"ISO8601 or relative\",\n      \"entity\": \"optional string\",\n      \"key_points\": [\"string\", \"...\"]\n    }\n  ],\n  \"uncertainties\": [\n    {\n      \"reason\": \"string (např. chybí zdroj/čas)\",\n      \"impact\": \"low|medium|high\",\n      \"what_would_help\": \"string\"\n    }\n  ],\n  \"recommendations\": [\n    {\n      \"action\": \"string, neškodlivé a legální\",\n      \"rationale\": \"string\",\n      \"priority\": \"low|medium|high\"\n    }\n  ],\n  \"risk_flags\": [\"...\"],\n  \"citations\": [\n    {\"source_id\":\"string\",\"note\":\"co přesně dokládá\"}\n  ]\n}\n```\n\n## Validace\n\n* Musí být validní JSON.\n* Nepřidávej HTML, markdown ani extra komentáře.\n* Pokud nic nesporného nenajdeš, vrať prázdné `contradictions` a odpovídající `uncertainties`.\n\n## GUARDRAILY & ETIKA\n\n* Rámování: **„digital consistency / epistemic hygiene\"**, nikdy „stalking\" nebo „odhalování nevěry\".\n* Žádné osobní soudy, žádná klinická diagnostika.\n* Opatrnost u OCR nízké kvality: označ `risk_flags: [\"low_quality_ocr\"]`.\n* Když vstupy nestačí, přiznej nejistotu a doporuč neškodný, legální krok (např. kalendář, výpis, potvrzení).\n"

      assert prompt.user ==
               "question: Test question?\n\npolicy:\n  framing: \"digital_consistency\"\n  tone: \"neutral_probabilistic\"\n  language: \"cs\"\n\ntimeline:\n\n\nartifacts:\n  (none)\n"
    end

    test "byte-exact golden output: custom policy with quotes/newline in text and an artifact" do
      prompt =
        ContradictionAnalyzer.build_prompt(
          "Custom policy test?",
          [
            %{
              source_id: "s1",
              timestamp: "2025-01-01T00:00:00Z",
              text: "hello \"world\"\nwith newline",
              metadata: %{}
            }
          ],
          [%{source_id: "a1", kind: "image", text: "artifact text", metadata: %{}}],
          %{framing: "custom_framing", tone: "custom_tone", language: "en"}
        )

      assert prompt.system ==
               "Jsi analytický model pro **epistemickou konzistenci**.\nTvůj úkol: z poskytnutého kontextu (časované výroky, texty, screenshoty, transkripty) vyhodnotit:\n\n1. **kontradikce** a rozpory,\n2. **stabilitu výpovědí v čase**,\n3. **pravděpodobnostní skóre důvěry/konzistence**,\n4. **časovou osu a citace**,\n5. **praktická, neškodlivá doporučení**.\n\nPracuj **fakticky, skromně, bez obvinění**. Nepoužívej absolutní soudy. Nepřidávej nic mimo vstupní kontext.\nPokud data nestačí, řekni to. Preferuj jazyk: **čeština**.\n\nVýstup musí být **platný JSON** dle schématu v developer promptu. Nesmí obsahovat nic navíc.\n"

      assert prompt.developer ==
               "## Vstupy\n\nDostaneš:\n\n* `question`: konkrétní dotaz (např. „Je v konverzaci rozpor ohledně data?\")\n* `timeline`: seznam záznamů s časem a obsahem\n* `artifacts`: volitelně stručné extrakty/snapshots (text vytažený z obrázků/Screenshots/OCR)\n* `policy`: volitelné zásady (např. rámování „digital consistency\")\n\n## Požadavky na chování\n\n* **Žádné domněnky mimo data**.\n* **Citace povinné**: každé tvrzení o rozporu doplň `citations` s odkazem na `source_id` a `char_range` nebo `excerpt`.\n* **Jazyk pravděpodobnosti**: „pravděpodobné\", „neprůkazné\", „nelze určit\".\n* **Bez diagnostiky osobnosti, bez morálky**.\n* **Bez PII navíc**; neexponuj nic, co není ve vstupu.\n\n## Scoring\n\n* `consistency_score` ∈ [0,1] (1 = zcela konzistentní s dostupnými daty)\n* `trust_shift_delta` ∈ [-1,1] (změna důvěry v čase; záporné = pokles)\n* `risk_flags`: [ \"missing_context\", \"temporal_conflict\", \"value_claim\", \"hearsay\", \"low_quality_ocr\" ]\n\n## JSON Schema (výstup)\n\n```json\n{\n  \"summary\": \"string, stručné shrnutí (max 3 věty)\",\n  \"consistency_score\": 0.0,\n  \"trust_shift_delta\": 0.0,\n  \"contradictions\": [\n    {\n      \"id\": \"string\",\n      \"type\": \"temporal|semantic|numeric|commitment\",\n      \"statement_a\": {\"source_id\":\"string\",\"excerpt\":\"string\"},\n      \"statement_b\": {\"source_id\":\"string\",\"excerpt\":\"string\"},\n      \"explanation\": \"string, proč jde o rozpor\",\n      \"severity\": \"low|medium|high\",\n      \"citations\": [\n        {\"source_id\":\"string\",\"char_range\":[start,end]}\n      ]\n    }\n  ],\n  \"timeline_findings\": [\n    {\n      \"source_id\": \"string\",\n      \"timestamp\": \"ISO8601 or relative\",\n      \"entity\": \"optional string\",\n      \"key_points\": [\"string\", \"...\"]\n    }\n  ],\n  \"uncertainties\": [\n    {\n      \"reason\": \"string (např. chybí zdroj/čas)\",\n      \"impact\": \"low|medium|high\",\n      \"what_would_help\": \"string\"\n    }\n  ],\n  \"recommendations\": [\n    {\n      \"action\": \"string, neškodlivé a legální\",\n      \"rationale\": \"string\",\n      \"priority\": \"low|medium|high\"\n    }\n  ],\n  \"risk_flags\": [\"...\"],\n  \"citations\": [\n    {\"source_id\":\"string\",\"note\":\"co přesně dokládá\"}\n  ]\n}\n```\n\n## Validace\n\n* Musí být validní JSON.\n* Nepřidávej HTML, markdown ani extra komentáře.\n* Pokud nic nesporného nenajdeš, vrať prázdné `contradictions` a odpovídající `uncertainties`.\n\n## GUARDRAILY & ETIKA\n\n* Rámování: **„digital consistency / epistemic hygiene\"**, nikdy „stalking\" nebo „odhalování nevěry\".\n* Žádné osobní soudy, žádná klinická diagnostika.\n* Opatrnost u OCR nízké kvality: označ `risk_flags: [\"low_quality_ocr\"]`.\n* Když vstupy nestačí, přiznej nejistotu a doporuč neškodný, legální krok (např. kalendář, výpis, potvrzení).\n"

      assert prompt.user ==
               "question: Custom policy test?\n\npolicy:\n  framing: \"custom_framing\"\n  tone: \"custom_tone\"\n  language: \"en\"\n\ntimeline:\n  - source_id: \"s1\"\n    timestamp: \"2025-01-01T00:00:00Z\"\n    text: \"hello \\\"world\\\" with newline\"\n\n\nartifacts:\n  - source_id: \"a1\"\n    kind: \"image\"\n    text: \"artifact text\"\n\n"
    end

    test "default_policy/0 still returns the expected map (unchanged by migration)" do
      assert ContradictionAnalyzer.default_policy() == %{
               framing: "digital_consistency",
               tone: "neutral_probabilistic",
               language: "cs"
             }
    end

    test "build_prompt/4 always returns exactly the three expected keys" do
      prompt = ContradictionAnalyzer.build_prompt("q?", [], [])
      assert Map.keys(prompt) |> Enum.sort() == [:developer, :system, :user]
    end
  end
end
