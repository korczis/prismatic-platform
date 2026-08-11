/* Prismatic DD — ILUSTRATIVNÍ DEMO DATA (fiktivní subjekt). Žádná reálná kauza.
   Inline (žádný fetch) → funguje přes file://. */
window.DD = {
  meta: {
    caseId: "DD-DEMO-VLTAVA-2026-06",
    generated: "2026-06-10",
    analyst: "Demo Analyst",
    disclaimer: "Ukázková data — fiktivní subjekt 'Vltava Energo Holding a.s.'. Nejde o reálnou due-diligence kauzu."
  },
  subject: {
    name: "Vltava Energo Holding a.s.",
    ico: "DEMO-471 028 33",
    sector: "Distribuce a obchod s energií",
    jurisdiction: "CZ",
    founded: "2014",
    employees: "≈ 420",
    revenue: "2,1 mld. Kč (FY2025, odhad)",
    status: "Pre-LOI prověrka",
    riskScore: 62,
    riskBand: "Zvýšené riziko",
    confidence: 0.78
  },
  stats: [
    { k: "Entit v síti", v: "11", d: "společnosti, osoby, aktiva", accent: "cyan" },
    { k: "Zjištění", v: "15", d: "napříč 6 kategoriemi", accent: "amber" },
    { k: "Red flags", v: "3", d: "vysoká / kritická závažnost", accent: "red" },
    { k: "Zdrojů", v: "9", d: "veřejné registry + OSINT", accent: "green" }
  ],
  // radar — 0..100 (vyšší = horší/rizikovější)
  riskDimensions: {
    labels: ["Vlastnická struktura", "Sankce / PEP", "Finanční zdraví", "Litigace", "Reputace", "Compliance"],
    values: [74, 38, 55, 61, 49, 70]
  },
  // doughnut — rozložení zjištění dle závažnosti
  severity: {
    labels: ["Kritická", "Vysoká", "Střední", "Nízká", "Info"],
    values: [1, 2, 5, 4, 3],
    colors: ["#f43f5e", "#fb7185", "#f5a524", "#34d399", "#38bdf8"]
  },
  // bar — zjištění dle kategorie
  byCategory: {
    labels: ["Vlastnictví/UBO", "Finance", "Litigace", "Compliance", "Reputace", "Sankce/PEP"],
    values: [4, 3, 2, 3, 2, 1]
  },
  // confidence napříč vyšetřovacími vlnami (line)
  waves: {
    labels: ["ARES", "Sbírka listin", "ISIR", "Justice.cz", "Sankce", "Média", "UBO chain", "Syntéza"],
    confidence: [0.95, 0.88, 0.9, 0.82, 0.97, 0.6, 0.66, 0.78]
  },
  // graph nodes — type: company|person|asset|ubo; risk: low|medium|high
  entities: [
    { id: "VEH", label: "Vltava Energo Holding a.s.", type: "company", risk: "medium", note: "Cílový subjekt prověrky", x: 0.50, y: 0.50 },
    { id: "VES", label: "Vltava Energo Servis s.r.o.", type: "company", risk: "low", note: "Dceřiná — provoz a údržba", x: 0.30, y: 0.30 },
    { id: "VET", label: "VE Trading s.r.o.", type: "company", risk: "high", note: "Dceřiná — obchodování; vazba na offshore", x: 0.72, y: 0.30 },
    { id: "MERIDIAN", label: "Meridian Capital Ltd (CY)", type: "company", risk: "high", note: "Majoritní akcionář, Kypr — neprůhledná struktura", x: 0.50, y: 0.16 },
    { id: "KSP", label: "K. Sobotka", type: "person", risk: "medium", note: "Předseda představenstva, statutár", x: 0.20, y: 0.62 },
    { id: "JNV", label: "J. Navrátil", type: "person", risk: "low", note: "Místopředseda, provozní ředitel", x: 0.34, y: 0.78 },
    { id: "UBO1", label: "A. Petrov (UBO?)", type: "ubo", risk: "high", note: "Pravděpodobný skutečný majitel přes Meridian — nepotvrzeno", x: 0.50, y: 0.04 },
    { id: "NOMINEE", label: "Aurora Nominees (BVI)", type: "company", risk: "high", note: "Nominee mezi Meridian a UBO", x: 0.66, y: 0.08 },
    { id: "ASSET1", label: "Rozvodna Vltava-Sever", type: "asset", risk: "low", note: "Klíčové infrastrukturní aktivum", x: 0.80, y: 0.58 },
    { id: "LENDER", label: "ČS Energo Bank (syndikát)", type: "company", risk: "low", note: "Hlavní věřitel, kovenanty", x: 0.74, y: 0.74 },
    { id: "COUNTER", label: "GazPro Trans AG", type: "company", risk: "medium", note: "Klíčový dodavatel — sledovat sankční expozici", x: 0.88, y: 0.20 }
  ],
  edges: [
    { from: "MERIDIAN", to: "VEH", label: "62 % akcií", kind: "ownership" },
    { from: "KSP", to: "VEH", label: "statutár", kind: "control" },
    { from: "JNV", to: "VEH", label: "statutár", kind: "control" },
    { from: "VEH", to: "VES", label: "100 %", kind: "ownership" },
    { from: "VEH", to: "VET", label: "100 %", kind: "ownership" },
    { from: "VET", to: "COUNTER", label: "dodávky", kind: "trade" },
    { from: "MERIDIAN", to: "NOMINEE", label: "drženo přes", kind: "ownership" },
    { from: "NOMINEE", to: "UBO1", label: "UBO (?)", kind: "ownership" },
    { from: "VES", to: "ASSET1", label: "provozuje", kind: "control" },
    { from: "LENDER", to: "VEH", label: "úvěr 480 mil.", kind: "finance" },
    { from: "KSP", to: "VET", label: "dříve jednatel", kind: "control" }
  ],
  findings: [
    { id: "F-01", title: "Majoritní akcionář drží podíl přes kyperskou Meridian Capital s neprůhlednou strukturou", category: "Vlastnictví/UBO", severity: "high", confidence: 0.71, source: "ARES + obchodní rejstřík CY", date: "2026-06-03", status: "potvrzeno" },
    { id: "F-02", title: "Řetězec UBO končí u nominee subjektu Aurora Nominees (BVI) — skutečný majitel nepotvrzen", category: "Vlastnictví/UBO", severity: "critical", confidence: 0.58, source: "OpenCorporates + ICIJ Offshore", date: "2026-06-05", status: "hypotéza" },
    { id: "F-03", title: "VE Trading obchoduje s GazPro Trans AG — riziko nepřímé sankční expozice", category: "Sankce/PEP", severity: "high", confidence: 0.66, source: "EU/OFAC sankční seznamy + faktury (dataroom)", date: "2026-06-06", status: "k prověření" },
    { id: "F-04", title: "Pokles provozního cash-flow o 18 % meziročně (FY2024→FY2025)", category: "Finance", severity: "medium", confidence: 0.84, source: "Sbírka listin — účetní závěrky", date: "2026-06-02", status: "potvrzeno" },
    { id: "F-05", title: "Úvěrový kovenant (DSCR ≥ 1,3) na hranici splnění — riziko porušení při poklesu marží", category: "Finance", severity: "medium", confidence: 0.79, source: "Úvěrová smlouva (dataroom)", date: "2026-06-04", status: "potvrzeno" },
    { id: "F-06", title: "Tři aktivní insolvenční řízení proti dodavatelům v řetězci", category: "Litigace", severity: "medium", confidence: 0.9, source: "ISIR", date: "2026-06-03", status: "potvrzeno" },
    { id: "F-07", title: "Předseda představenstva byl dříve jednatelem dnes zaniklé firmy s exekucemi", category: "Litigace", severity: "high", confidence: 0.62, source: "Justice.cz + Centrální evidence exekucí", date: "2026-06-05", status: "k prověření" },
    { id: "F-08", title: "Chybějící zveřejnění účetní závěrky FY2025 ve sbírce listin po zákonné lhůtě", category: "Compliance", severity: "medium", confidence: 0.88, source: "Sbírka listin", date: "2026-06-02", status: "potvrzeno" },
    { id: "F-09", title: "Neúplný zápis skutečného majitele v evidenci ESM", category: "Compliance", severity: "high", confidence: 0.74, source: "Evidence skutečných majitelů (ESM)", date: "2026-06-04", status: "potvrzeno" },
    { id: "F-10", title: "Politicky exponovaná osoba v blízkém okolí akcionáře (rodinná vazba)", category: "Sankce/PEP", severity: "medium", confidence: 0.55, source: "OSINT média + PEP databáze", date: "2026-06-06", status: "hypotéza" },
    { id: "F-11", title: "Negativní mediální pokrytí ohledně provozní spolehlivosti rozvodny (2 incidenty)", category: "Reputace", severity: "low", confidence: 0.7, source: "Media monitoring", date: "2026-06-05", status: "potvrzeno" },
    { id: "F-12", title: "Koncentrace tržeb — 1 odběratel tvoří ≈ 34 % obratu", category: "Finance", severity: "medium", confidence: 0.81, source: "Účetní závěrky + dataroom", date: "2026-06-04", status: "potvrzeno" },
    { id: "F-13", title: "Klíčové aktivum (rozvodna) zatíženo zástavním právem ve prospěch syndikátu", category: "Compliance", severity: "low", confidence: 0.92, source: "Katastr nemovitostí", date: "2026-06-02", status: "potvrzeno" },
    { id: "F-14", title: "Souběh funkcí statutára napříč dceřinými společnostmi — riziko střetu zájmů", category: "Reputace", severity: "low", confidence: 0.77, source: "Obchodní rejstřík", date: "2026-06-03", status: "potvrzeno" },
    { id: "F-15", title: "Stabilní vztah s hlavním věřitelem, žádné prodlení ve splátkách (12 m)", category: "Finance", severity: "info", confidence: 0.86, source: "Úvěrová historie (dataroom)", date: "2026-06-04", status: "potvrzeno" }
  ],
  trace: [
    { stage: "Zdroj", title: "Veřejné registry + dataroom", body: "ARES, Sbírka listin, ISIR, Justice.cz, ESM, katastr; doplněno OSINT (média, offshore leaks) a interní dataroom (smlouvy, závěrky).", prov: "9 zdrojů · 41 dokumentů" },
    { stage: "Signál", title: "Slabé signály a rozpory", body: "Kyperský majoritní akcionář, neúplný zápis UBO, vazba dceřiné firmy na sankčně citlivého dodavatele, opožděné zveřejnění závěrky.", prov: "23 signálů → 15 zjištění" },
    { stage: "Interpretace", title: "Vážení a kalibrace důvěry", body: "Každé zjištění označeno zdrojem a kalibrovanou důvěrou. Inferované (UBO, PEP) drženy jako hypotézy, nikoli fakta.", prov: "confidence 0,55–0,92" },
    { stage: "Hypotéza", title: "Konkurující výklady", body: "H1: legitimní offshore optimalizace. H2: zastírání skutečného majitele. Rozhoduje doplnění UBO řetězce a sankční prověrka dodavatele.", prov: "2 otevřené hypotézy" },
    { stage: "Závěr", title: "Podmíněné doporučení", body: "Pokračovat do fáze potvrzovací DD s podmínkami: doložit UBO, vyřešit sankční expozici VE Trading, sjednat nápravu compliance nedostatků před LOI.", prov: "verdikt: AMBER / podmíněně" }
  ],
  report: {
    verdict: "AMBER — podmíněně pokračovat",
    summary: "Cílový subjekt vykazuje životaschopné jádro (stabilní věřitelský vztah, klíčové infrastrukturní aktivum), ale nese tři materiální red flags: neprůhledný UBO řetězec přes offshore nominee, nepřímou sankční expozici obchodní divize a souběh compliance nedostatků. Žádný z nálezů není sám o sobě deal-breaker; jejich souběh ale vyžaduje rozřešení před LOI.",
    conditions: [
      "Doložit skutečného majitele (UBO) až k fyzické osobě s důkazní stopou.",
      "Provést cílenou sankční prověrku dodavatelského řetězce VE Trading (EU/OFAC).",
      "Vyžádat nápravu compliance: doplnění ESM, zveřejnění závěrky FY2025.",
      "Posoudit koncentraci tržeb a kovenant DSCR v citlivostní analýze."
    ],
    monitor: [
      "Vývoj sankčního režimu vůči dodavateli GazPro Trans AG.",
      "Plnění úvěrových kovenantů v dalším kvartálu."
    ]
  },
  // Detailní analýza účastníků — per-entity DD profil
  participants: [
    {
      id: "MERIDIAN", name: "Meridian Capital Ltd", type: "Společnost (akcionář)", role: "Majoritní akcionář — 62 % VEH",
      jurisdiction: "Kypr (CY)", riskBand: "Vysoké", riskScore: 78, confidence: 0.71, priority: 1,
      summary: "Kyperská holdingová společnost s neprůhlednou vlastnickou strukturou, kterou nelze beze zbytku dohledat až k fyzické osobě. Drží kontrolní podíl v cílovém subjektu.",
      ownership: "62 % akcií VEH; dále drží podíl přes Aurora Nominees (BVI)",
      checks: [
        { label: "Sankční seznam (EU/OFAC/UN)", result: "Bez shody", state: "ok" },
        { label: "Skutečný majitel (UBO)", result: "Řetězec nedohledán — nominee BVI", state: "bad" },
        { label: "Účetní transparentnost", result: "Omezené zveřejňování (CY)", state: "warn" },
        { label: "Soudní spory", result: "Bez veřejných záznamů", state: "ok" }
      ],
      flags: [
        { label: "Offshore nominee v řetězci vlastnictví", severity: "critical" },
        { label: "UBO nepotvrzen k fyzické osobě", severity: "high" }
      ],
      findings: ["F-01", "F-02", "F-09"],
      assessment: "Hlavní zdroj strukturálního rizika transakce. Bez doložení skutečného majitele nelze vyloučit zastírání vlastnictví ani posoudit sankční/PEP expozici na úrovni UBO. Doporučeno podmínit pokračování průkazem UBO s důkazní stopou.",
      actions: ["Vyžádat strukturu vlastnictví až k fyzické osobě", "Nezávislé ověření přes corporate registry CY + BVI", "Right-to-information dotaz na nominee"]
    },
    {
      id: "VEH", name: "Vltava Energo Holding a.s.", type: "Společnost (cíl)", role: "Předmět prověrky",
      jurisdiction: "ČR", riskBand: "Střední", riskScore: 62, confidence: 0.82, priority: 2,
      summary: "Cílová holdingová společnost. Životaschopné provozní jádro a klíčové infrastrukturní aktivum, zatížené compliance nedostatky a koncentrací tržeb.",
      ownership: "Ovládána Meridian Capital (62 %); 100% vlastník VES a VET",
      checks: [
        { label: "Insolvenční rejstřík (ISIR)", result: "Bez aktivního řízení", state: "ok" },
        { label: "Zveřejnění závěrky FY2025", result: "Po lhůtě nezveřejněno", state: "bad" },
        { label: "Evidence skutečných majitelů", result: "Neúplný zápis", state: "warn" },
        { label: "Úvěrová historie", result: "Bez prodlení (12 m)", state: "ok" }
      ],
      flags: [
        { label: "Neúplný zápis ESM", severity: "high" },
        { label: "Opožděné zveřejnění závěrky", severity: "medium" },
        { label: "Koncentrace tržeb (1 odběratel ≈ 34 %)", severity: "medium" }
      ],
      findings: ["F-04", "F-08", "F-09", "F-12", "F-15"],
      assessment: "Provozně i finančně řiditelný subjekt s opravitelnými nedostatky. Compliance nálezy lze adresovat nápravnými podmínkami před LOI; koncentraci tržeb zohlednit v ocenění a citlivostní analýze.",
      actions: ["Vyžádat nápravu ESM + zveřejnění závěrky", "Citlivostní analýza na ztrátu klíčového odběratele", "Ověřit kovenant DSCR"]
    },
    {
      id: "VET", name: "VE Trading s.r.o.", type: "Společnost (dcera)", role: "Obchodní divize — 100% dcera",
      jurisdiction: "ČR", riskBand: "Vysoké", riskScore: 73, confidence: 0.66, priority: 1,
      summary: "Obchodní dceřiná společnost s přímou vazbou na sankčně citlivého zahraničního dodavatele. Hlavní kanál nepřímé sankční expozice skupiny.",
      ownership: "100% dcera VEH",
      checks: [
        { label: "Sankční expozice protistran", result: "Riziko — dodavatel GazPro Trans", state: "bad" },
        { label: "Statutární orgán", result: "Souběh s VEH (K. Sobotka, dříve)", state: "warn" },
        { label: "Insolvenční rejstřík", result: "Bez záznamu", state: "ok" }
      ],
      flags: [
        { label: "Nepřímá sankční expozice přes dodavatele", severity: "high" },
        { label: "Personální souběh statutára", severity: "low" }
      ],
      findings: ["F-03", "F-14"],
      assessment: "Vyžaduje cílenou sankční prověrku dodavatelského řetězce (EU/OFAC) a smluvní revizi. Při potvrzení sankční vazby je nutné zvážit carve-out divize nebo restrukturalizaci dodávek před uzavřením.",
      actions: ["Sankční screening všech protistran VE Trading", "Revize obchodních smluv na sankční doložky", "Zvážit carve-out / náhradu dodavatele"]
    },
    {
      id: "UBO1", name: "A. Petrov", type: "Fyzická osoba (UBO?)", role: "Pravděpodobný skutečný majitel",
      jurisdiction: "neurčeno", riskBand: "Vysoké", riskScore: 70, confidence: 0.55, priority: 1,
      summary: "Inferovaný skutečný majitel na konci offshore řetězce (Meridian → Aurora Nominees → ?). Identita ani PEP status nejsou potvrzeny — drženo jako hypotéza.",
      ownership: "Nepřímá kontrola přes nominee (nepotvrzeno)",
      checks: [
        { label: "Identita potvrzena", result: "Ne — inferováno z leaks", state: "bad" },
        { label: "PEP status", result: "Možná vazba (rodinná) — nepotvrzeno", state: "warn" },
        { label: "Sankční seznam", result: "Nelze prověřit bez identity", state: "warn" }
      ],
      flags: [
        { label: "Identita skutečného majitele nepotvrzena", severity: "critical" },
        { label: "Možná PEP vazba", severity: "medium" }
      ],
      findings: ["F-02", "F-10"],
      assessment: "Klíčová otevřená otázka celé prověrky. Bez potvrzení identity nelze uzavřít KYC/AML ani sankční/PEP posouzení. Inferované závěry NESMÍ být prezentovány jako fakt — vyžadují tvrdý důkaz.",
      actions: ["Potvrdit identitu UBO nezávislým zdrojem", "Po potvrzení: PEP + sankční screening", "AML eskalace při přetrvávající neprůhlednosti"]
    },
    {
      id: "KSP", name: "K. Sobotka", type: "Fyzická osoba (statutár)", role: "Předseda představenstva VEH",
      jurisdiction: "ČR", riskBand: "Střední", riskScore: 58, confidence: 0.62, priority: 2,
      summary: "Statutární ředitel cílového subjektu s historickou vazbou na zaniklou společnost, vůči níž byly vedeny exekuce. Personální souběh napříč skupinou.",
      ownership: "Bez majetkové účasti (statutár)",
      checks: [
        { label: "Centrální evidence exekucí", result: "Historická vazba (zaniklá firma)", state: "warn" },
        { label: "Diskvalifikace statutára", result: "Bez záznamu", state: "ok" },
        { label: "Insolvence osobní", result: "Bez záznamu", state: "ok" }
      ],
      flags: [
        { label: "Dřívější jednatel firmy s exekucemi", severity: "high" },
        { label: "Souběh funkcí ve skupině", severity: "low" }
      ],
      findings: ["F-07", "F-14"],
      assessment: "Reputační a governance riziko střední úrovně. Historická vazba sama o sobě není diskvalifikující, ale vyžaduje vysvětlení a posouzení v kontextu řízení skupiny. Doporučen pohovor a doplnění životopisné prověrky.",
      actions: ["Doplnit background check (kariéra, předchozí mandáty)", "Management interview", "Posoudit governance / střet zájmů"]
    },
    {
      id: "COUNTER", name: "GazPro Trans AG", type: "Společnost (protistrana)", role: "Klíčový dodavatel VE Trading",
      jurisdiction: "zahraničí", riskBand: "Střední", riskScore: 64, confidence: 0.6, priority: 2,
      summary: "Zahraniční dodavatel v citlivém sektoru. Bez přímé sankce, ale s rizikovým profilem vyžadujícím průběžné sledování sankčního režimu.",
      ownership: "Bez majetkové vazby na skupinu",
      checks: [
        { label: "Aktuální sankční seznamy", result: "Bez přímé shody", state: "ok" },
        { label: "Sektorové / sekundární sankce", result: "Riziko — sledovat", state: "warn" },
        { label: "Reputační rešerše", result: "Smíšené signály", state: "warn" }
      ],
      flags: [
        { label: "Riziko sekundárních sankcí", severity: "medium" }
      ],
      findings: ["F-03"],
      assessment: "Zdroj nepřímé expozice skupiny. Doporučeno zařadit na watchlist a smluvně ošetřit pro případ změny sankčního režimu (ukončovací doložka, náhradní dodavatel).",
      actions: ["Zařadit na sankční watchlist", "Smluvní exit doložka", "Identifikovat náhradního dodavatele"]
    },
    {
      id: "LENDER", name: "ČS Energo Bank (syndikát)", type: "Společnost (věřitel)", role: "Hlavní věřitel — úvěr 480 mil. Kč",
      jurisdiction: "ČR", riskBand: "Nízké", riskScore: 28, confidence: 0.86, priority: 3,
      summary: "Stabilní bankovní věřitel se zástavním právem ke klíčovému aktivu. Vztah bez prodlení, představuje spíše kotvu stability než riziko.",
      ownership: "Bez majetkové účasti; zástava na rozvodně Vltava-Sever",
      checks: [
        { label: "Úvěrová historie", result: "Bez prodlení (12 m)", state: "ok" },
        { label: "Kovenanty", result: "DSCR na hranici — sledovat", state: "warn" },
        { label: "Zástavní práva", result: "Řádně zapsána (katastr)", state: "ok" }
      ],
      flags: [
        { label: "Kovenant DSCR ≥ 1,3 na hranici", severity: "medium" }
      ],
      findings: ["F-05", "F-13", "F-15"],
      assessment: "Pozitivní faktor. Riziko je pouze v napjatém kovenantu při poklesu marží — řešitelné finanční citlivostní analýzou a případně refinancováním.",
      actions: ["Modelovat kovenant v citlivostní analýze", "Posoudit refinancovatelnost"]
    }
  ]
};
