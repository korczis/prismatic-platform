defmodule PrismaticWeb.Contexts.CriminalComplaintTemplate do
  @moduledoc """
  Template generator for criminal complaints according to Czech Criminal Procedure Code.

  Provides a structured template for filing criminal complaints (trestní oznámení) 
  with all required legal components and proper formatting according to Czech law.

  ## Legal Framework

  Based on:
  - Act No. 141/1961 Coll., Criminal Procedure Code (Trestní řád)
  - Section 158 and following - Criminal proceedings initiation
  - Section 160 - Filing criminal complaints
  - Section 163 - Content requirements for criminal complaints

  ## Template Structure

  1. Header with filing location and authority
  2. Complainant identification
  3. Factual circumstances description
  4. Legal qualification fields
  5. Evidence list
  6. Formal conclusion

  All templates include explanatory comments in [brackets] for guidance.
  """

  @doc """
  Generates a complete criminal complaint template according to Czech Criminal Procedure Code.

  Returns a structured template with all required legal components and 
  explanatory comments for proper completion.

  ## Options

  - `:authority` - Filing authority (default: "Policie České republiky")
  - `:location` - Filing location (default: "[Místo podání]")
  - `:format` - Output format (:text, :html) (default: :text)

  ## Example

      iex> template = CriminalComplaintTemplate.generate_template()
      iex> String.contains?(template, "TRESTNÍ OZNÁMENÍ")
      true
  """
  @spec generate_template(term()) :: term()
  def generate_template(opts \\ []) do
    authority = Keyword.get(opts, :authority, "Policie České republiky")
    location = Keyword.get(opts, :location, "[Místo podání]")
    format = Keyword.get(opts, :format, :text)

    template_content = build_template_content(authority, location)

    case format do
      :html -> format_as_html(template_content)
      :text -> template_content
    end
  end

  @doc """
  Generates template specifically for cybercrime complaints.

  Includes specialized sections for digital evidence and cyber incidents.
  """
  @spec generate_cybercrime_template(term()) :: term()
  def generate_cybercrime_template(opts \\ []) do
    base_template = generate_template(opts)
    cybercrime_additions = build_cybercrime_additions()

    base_template <> "\n\n" <> cybercrime_additions
  end

  @doc """
  Generates template for economic crime complaints.

  Includes specialized sections for financial evidence and business relationships.
  """
  @spec generate_economic_crime_template(term()) :: term()
  def generate_economic_crime_template(opts \\ []) do
    base_template = generate_template(opts)
    economic_additions = build_economic_crime_additions()

    base_template <> "\n\n" <> economic_additions
  end

  @doc """
  Validates that a criminal complaint contains all required elements.

  Returns `{:ok, []}` if valid, `{:error, missing_elements}` if incomplete.
  """
  @spec validate_complaint(term()) :: :ok | {:error, term()}
  def validate_complaint(complaint_text) do
    required_elements = [
      "TRESTNÍ OZNÁMENÍ",
      "Oznamovatel:",
      "SKUTKOVÉ OKOLNOSTI",
      "PRÁVNÍ KVALIFIKACE",
      "DŮKAZY",
      "podpis"
    ]

    missing =
      Enum.filter(required_elements, fn element ->
        not String.contains?(complaint_text, element)
      end)

    case missing do
      [] -> {:ok, []}
      missing_list -> {:error, missing_list}
    end
  end

  # Private functions

  defp build_template_content(authority, location) do
    """
    #{location}
    [Vyplnit konkrétní adresu podání - např. "Praha", "Brno", nebo konkrétní služebna policie]

    #{authority}
    [Příslušný útvar policie - např. "Krajské ředitelství policie Praha", "Obvodní oddělení Brno-město"]

    ════════════════════════════════════════════════════════════════════════════════
                                 TRESTNÍ OZNÁMENÍ
                        podle § 158 a násl. trestního řádu
    ════════════════════════════════════════════════════════════════════════════════

    I. IDENTIFIKACE OZNAMOVATELE

    Oznamovatel:
    Jméno a příjmení: [Celé jméno oznamovatele]
    Datum narození: [Den.měsíc.rok]
    Rodné číslo: [Rodné číslo pokud je známo]
    Státní občanství: [Většinou "česká"]
    Trvalé bydliště: [Úplná adresa včetně PSČ]

    Kontaktní údaje:
    Telefon: [Telefonní číslo pro případný kontakt]
    E-mail: [E-mailová adresa]

    [V případě právnické osoby:]
    Název: [Obchodní firma nebo název]
    IČO: [Identifikační číslo osoby]
    Sídlo: [Úplná adresa sídla]
    Zastoupená: [Jméno a funkce oprávněného zástupce]

    ────────────────────────────────────────────────────────────────────────────────

    II. SKUTKOVÉ OKOLNOSTI

    [Detailní popis skutečností, které mohou naplňovat znaky trestného činu.
     Uvádějte chronologicky, objektivně a fakticky správně:]

    Místo činu: [Přesná adresa nebo lokace]
    Čas činu: [Datum a čas, pokud je známý]

    Popis události:
    [Zde popište podrobně, co se stalo. Uveďte:]
    - [Kdo se činu dopustil (pokud je známo)]
    - [Jakým způsobem byl čin spáchán]
    - [Jaké následky čin způsobil]
    - [Jaká byla způsobena škoda (materiální i nemateriální)]
    - [Kdo byli případní svědci]
    - [Další relevantní okolnosti]

    Osoby involved:

    Podezřelá osoba:
    Jméno: [Jméno a příjmení, pokud je známo]
    Bydliště: [Adresa, pokud je známa]
    Další identifikační údaje: [Věk, popis, RČ apod.]

    Poškozená osoba:
    Jméno: [Pokud není totožná s oznamovatelem]
    Vztah k oznamovateli: [Např. "manželka", "zaměstnanec" apod.]

    Svědci:
    1. [Jméno, adresa, telefon]
    2. [Jméno, adresa, telefon]
    [Další svědci podle potřeby]

    ────────────────────────────────────────────────────────────────────────────────

    III. PRÁVNÍ KVALIFIKACE

    [Vyplňte, pokud máte právní vzdělání nebo jste si jisti. Jinak ponechte prázdné.]

    Domnívám se, že popsané jednání naplňuje znaky trestného činu:

    Podle § [číslo paragrafu] zák. č. 40/2009 Sb., trestní zákoník:
    [Název trestného činu podle trestního zákoníku]

    Alternativně podle § [jiný paragraf]:
    [Další možná právní kvalifikace]

    [Pokud si nejste jisti právní kvalifikací, napište:]
    "Právní kvalifikaci ponechávám na posouzení příslušného orgánu."

    ────────────────────────────────────────────────────────────────────────────────

    IV. DŮKAZY

    [Uveďte všechny dostupné důkazy, které mohou pomoci při vyšetřování:]

    A) Listinné důkazy:
    - [Smlouvy, faktury, účtenky]
    - [Korespondence (e-maily, SMS, dopisy)]
    - [Bankovní výpisy, účetní doklady]
    - [Fotografie, screenshoty]
    - [Další písemné dokumenty]

    B) Věcné důkazy:
    - [Předměty související s činem]
    - [Poškozené věci]
    - [Nástroje použité k činu]
    - [Další hmotné důkazy]

    C) Digitální důkazy:
    - [Záznamy z bezpečnostních kamer]
    - [Počítačová data, soubory]
    - [Záznamy z mobilních telefonů]
    - [Internetová komunikace]
    - [Další elektronické důkazy]

    D) Osobní důkazy:
    - [Výpovědi svědků - viz sekce II]
    - [Znalecké posudky (pokud existují)]
    - [Lékařské zprávy (při ublížení na zdraví)]

    ────────────────────────────────────────────────────────────────────────────────

    V. ZPŮSOBENÁ ŠKODA

    Materiální škoda:
    Celková výše škody: [Částka v Kč]
    Specifikace škody:
    - [Detailní rozpis jednotlivých položek]
    - [Způsob vyčíslení škody]
    - [Doklady o výši škody]

    Nemateriální škoda:
    [Popis nemateriální újmy - duševní útrapy, poškození dobrého jména apod.]

    ────────────────────────────────────────────────────────────────────────────────

    VI. DALŠÍ PODSTATNÉ INFORMACE

    [Zde uveďte jakékoli další informace, které považujete za důležité:]
    - [Souvislosti s jinými trestnými činy]
    - [Předchozí konflikty s podezřelou osobou]
    - [Motivy činu]
    - [Další okolnosti]

    ────────────────────────────────────────────────────────────────────────────────

    VII. ŽÁDOST A PROHLÁŠENÍ

    Žádám příslušný orgán:
    - O prošetření uvedených skutečností
    - O zahájení trestního stíhání proti osobě/osobám odpovědným za popsané činy
    - O vyrozumění o výsledku šetření

    [Další specifické žádosti:]
    - [Např. zajištění důkazů, ochrana svědků apod.]

    PROHLÁŠENÍ:
    - Prohlašuji, že jsem uvedl/a pravdivé a úplné údaje
    - Jsem si vědom/a právních důsledků uvedení nepravdivých údajů
    - Souhlasím se zpracováním osobních údajů pro účely trestního řízení
    - [Případné další prohlášení]

    ────────────────────────────────────────────────────────────────────────────────

    VIII. ZÁVĚR

    Žádám o přijetí tohoto trestního oznámení a o jeho řádné prošetření v souladu s 
    platnými právními předpisy České republiky.

    V [místo] dne [datum]

    ................................
    [Jméno a příjmení oznamovatele]
    podpis

    ────────────────────────────────────────────────────────────────────────────────

    PŘÍLOHY:
    [Uveďte seznam všech přikládaných dokumentů:]
    1. [Název přílohy]
    2. [Název přílohy]
    3. [...]

    ════════════════════════════════════════════════════════════════════════════════

    PRÁVNÍ UPOZORNĚNÍ:

    - Toto je obecný template. Konkrétní případy mohou vyžadovat specifické úpravy.
    - Doporučuje se konzultace s právníkem při složitějších případech.
    - Úmyslné uvedení nepravdivých údajů může být trestně postižitelné.
    - Template je vytvořen podle stavu právní úpravy k roku 2024.

    ════════════════════════════════════════════════════════════════════════════════
    """
  end

  defp build_cybercrime_additions do
    """
    ════════════════════════════════════════════════════════════════════════════════
                            DODATEK PRO KYBERKRIMINALITU
    ════════════════════════════════════════════════════════════════════════════════

    IX. SPECIFICKÉ INFORMACE PRO POČÍTAČOVOU KRIMINALITU

    A) Technické údaje o incidentu:

    Typ útoku: [Malware, phishing, DDoS, hackerský útok, podvod apod.]
    Datum a čas incidentu: [Přesný čas začátku a konce]
    Trvání incidentu: [Jak dlouho incident probíhal]

    Postižené systémy:
    - Počítač/server: [Model, operační systém]
    - IP adresa: [Pokud je známa]
    - Doméno jméno: [Pokud je relevantní]
    - Software: [Postižené aplikace]

    B) Digitální stopy:

    Log soubory: [Cesta k logům, backup logů]
    IP adresy útočníka: [Pokud jsou známy]
    E-mailové adresy: [Podezřelé nebo podvodné]
    URL adresy: [Škodlivé odkazy]
    Hash hodnoty: [Malware, modifikované soubory]

    C) Způsob provedení:
    [Detailní technický popis útoku]
    - Metoda průniku do systému
    - Použité nástroje nebo techniky
    - Modifikované nebo ukradené soubory

    D) Digitální důkazy k zajištění:
    - Forensní kopie pevných disků
    - Zálohy systému z období před a po útoku
    - Síťová komunikace (pcap soubory)
    - Databáze logů
    - Screenshots obrazovky v době incidentu

    ════════════════════════════════════════════════════════════════════════════════
    """
  end

  defp build_economic_crime_additions do
    """
    ════════════════════════════════════════════════════════════════════════════════
                          DODATEK PRO HOSPODÁŘSKOU KRIMINALITU
    ════════════════════════════════════════════════════════════════════════════════

    IX. SPECIFICKÉ INFORMACE PRO HOSPODÁŘSKÉ TRESTNÉ ČINY

    A) Obchodní vztahy:

    Typ obchodního vztahu: [Smlouva, faktoring, úvěr, investice apod.]
    Datum uzavření: [Kdy byl vztah navázán]
    Výše transakce: [Celková částka v Kč]
    Platební podmínky: [Termíny, způsob plateb]

    Smluvní strany:
    Věřitel: [Název, IČO, adresa]
    Dlužník: [Název, IČO, adresa]
    Garanty/Ručitelé: [Pokud existují]

    B) Finanční dokumentace:

    Smlouvy: [Seznam všech relevantních smluv]
    Faktury: [Čísla faktur, data splatnosti]
    Bankovní účty: [Čísla účtů všech zúčastněných stran]
    Bankovní výpisy: [Období, která jsou k dispozici]
    Účetní dokumenty: [Rozvaha, výkaz zisků a ztrát]

    C) Způsob spáchání:
    [Konkrétní popis podvodného jednání]
    - Nepravdivé údaje v dokumentech
    - Zatajené informace
    - Fiktivní transakce
    - Neoprávněné dispozice s majetkem

    D) Finanční škoda:

    Přímá škoda: [Ztracené peníze, neoprávněně převedený majetek]
    Ušlý zisk: [Výše ušlého zisku včetně výpočtu]
    Úroky z prodlení: [Od data splatnosti]
    Náklady na vymáhání: [Právní náklady, soudní poplatky]

    E) Spojené osoby a firmy:
    [Mapa všech propojených subjektů]
    - Společníci, jednatelé
    - Propojené firmy
    - Rodinní příslušníci
    - Další ekonomické vazby

    ════════════════════════════════════════════════════════════════════════════════
    """
  end

  defp format_as_html(content) do
    content
    |> String.replace("\n", "<br>")
    |> String.replace(
      "════════════════════════════════════════════════════════════════════════════════",
      "<hr>"
    )
    |> String.replace(
      "────────────────────────────────────────────────────────────────────────────────",
      "<hr style='border-style: dashed;'>"
    )
    |> wrap_in_html()
  end

  defp wrap_in_html(content) do
    """
    <!DOCTYPE html>
    <html lang="cs">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>Template trestního oznámení</title>
        <style>
            body { font-family: 'Times New Roman', serif; margin: 40px; line-height: 1.6; }
            .header { text-align: center; font-weight: bold; font-size: 18px; }
            .section { margin: 20px 0; }
            .comment { color: #666; font-style: italic; }
            hr { margin: 20px 0; }
        </style>
    </head>
    <body>
        #{content}
    </body>
    </html>
    """
  end
end
