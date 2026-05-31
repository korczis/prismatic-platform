# Prismatic × Progressus × REDACTED: Executive Strategic Presentation

Tato interaktivní HTML5 prezentace a strategický dashboard byly vytvořeny na základě detailního auditu M&A transakce rezidenčního projektu **Nový Zeleneč** a technologického frameworku **Prismatic DD4M&A**.

Cílem je poskytnout vysoce profesionální a vizuálně úchvatný přehled transakčního stavu, IP bariér a strategických možností pro dva klíčové partnery:
1. **Radovan Janeček** (C-Level / Strategický business pohled)
2. **Klob** (Technologický moat / Produktový pohled)

---

## 🎨 Design & Funkce
*   **Obsidian Dark Mode**: Špičková vizuální estetika s neonovými akcenty, moderní typografií (`Outfit` a `Inter`) a skleněným (glassmorphism) designem.
*   **Interaktivní Vztahová Topologie (SVG Graph)**: Živý graf entit. Kliknutím na libovolný uzel grafu (např. *Tomáš Korčák*, *Prismatic Core*, *REDACTED*, *Verzus*, *Nový Zeleneč*) se v pravém panelu okamžitě zobrazí právní, technologické a majetkové vazby.
*   **Interaktivní Claims Auditor (Evidence Map)**: Umožňuje filtrovat a volit jednotlivá tvrzení z transakčního auditu. U každého tvrzení zobrazuje porovnání **Bezpečné a doložené formulace** (pro právníky a Radovana) vůči **Rizikovému marketingovému claimu**, společně se zhodnocením rizik.
*   **Interaktivní Strategická Matice**: Umožňuje porovnat tři modely spolupráce (*Licensing*, *Joint Venture*, *Strategic Partnership*) pomocí dynamických grafických indikátorů (Upside, Speed, Autonomy, Governance Risk) a podrobných sloupců výhod/nevýhod.
*   **Plynulá Navigace**: Podporuje klikání na sidebar, dolní ovládací panel a klávesové zkratky: šipky / mezerník / PageUp / PageDown (slajdy), `Home` / `End` (první / poslední), `1`–`8` (skok na slajd), `F` (fullscreen).
*   **Responsivita & tisk**: Optimalizováno pro iPad landscape (1024px) i portrait (820px) a obsahuje samostatný print stylesheet pro exekutivní výtisk.

---

## 🚀 Jak spustit prezentaci
Prezentace je **100% self-contained** (jeden soubor s embedded CSS/JS), ale je integrována do platformy Prismatic a servírována přes Phoenix.

**V platformě (doporučeno)**:
*   Po přihlášení otevřete `http://localhost:4000/hub/strategic-presentation` (autentizovaná route — prezentace obsahuje citlivá business data).
*   Servíruje `PrismaticWeb.StrategicPresentationController` přímo ze zdroje `apps/prismatic_web/priv/strategic_presentations/index.html`.

**Samostatně (offline náhled)**:
*   Otevřete soubor `apps/prismatic_web/priv/strategic_presentations/index.html` přímo v prohlížeči (Safari, Chrome, Firefox) nebo `open index.html` v dané složce.

Použijte šipky / mezerník (nebo klávesové zkratky výše) pro průchod slajdy.

---

## 📂 Souborová struktura
*   `index.html` - Kompletní kód aplikace (prezentace, data, interaktivní logiky, CSS stylování, ikony a animace).
*   `README.md` - Tato dokumentace.
