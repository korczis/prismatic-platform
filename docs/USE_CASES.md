# 100 USE CASES PRO PRISMATIC ECOSYSTEM

## KATEGORIE 1: ARGUMENTAČNÍ INTEGRITY (Epistator primary)

### USE CASE 1.1: Klamavé statistiky v ekonomické debatě

- **Input**: "Česká ekonomika roste pouze o 1% zatímco ostatní země EU rostou dvouciferně."
- **Agent**: Epistator
- **Modality**: `:deconstruct`
- **Action**: Detekce cherry-pickingu dat a falešné generalizace, oprava s reálným kontextem
- **ToneVector**: {formal: 0.9, precise: 0.87, educational: 0.76}

### USE CASE 1.2: Falešná kauzalita v reporting zdravotní krize

- **Input**: "Od začátku vakcinační kampaně stoupla incidence rakoviny."
- **Agent**: Epistator s Clarifier konzultací
- **Modality**: `:deconstruct_and_clarify`
- **Action**: Rozbor post hoc fallacy, vysvětlení korelace vs. kauzality
- **ToneVector**: {scientific: 0.92, accessible: 0.85, careful: 0.91}

### USE CASE 1.3: Argumentum ad hominem v politické debatě

- **Input**: "Její návrh nemůžeme brát vážně, vždyť se podívejte na její minulost!"
- **Agent**: Epistator
- **Modality**: `:redirect`
- **Action**: Identifikace útoku na osobu místo na argument, přesměrování na věcnou stránku
- **ToneVector**: {firm: 0.82, respectful: 0.91, principled: 0.88}

### USE CASE 1.4: Falešné dilema v společenské otázce

- **Input**: "Buď přijmeme silnou kontrolu migrace, nebo se vzdáme naší bezpečnosti."
- **Agent**: Epistator
- **Modality**: `:deconstruct`
- **Action**: Dekonstrukce binární volby, představení komplexnějšího spektra možností
- **ToneVector**: {analytical: 0.89, balanced: 0.92, reflective: 0.79}

### USE CASE 1.5: Kluzký svah v legislativní diskuzi

- **Input**: "Pokud povolíme registrované partnerství, brzy budeme muset povolit i sňatky se zvířaty."
- **Agent**: Epistator
- **Modality**: `:deconstruct`
- **Action**: Analýza nepodloženého řetězce implikací, test logické integrity
- **ToneVector**: {reasoned: 0.87, calm: 0.91, factual: 0.94}

### USE CASE 1.6: Naturalistický klam v diskuzi o etice

- **Input**: "Přirozenost člověka je být všežravec, proto je vegetariánství nesprávné."
- **Agent**: Epistator
- **Modality**: `:deconstruct_and_support`
- **Action**: Rozbor přechodu od "je" k "má být", filozofické zasazení
- **ToneVector**: {philosophical: 0.89, precise: 0.91, nuanced: 0.88}

### USE CASE 1.7: Argument ze slamáka ve veřejné debatě

- **Input**: "Zastánci regulace zbraní chtějí odzbrojit všechny občany."
- **Agent**: Epistator
- **Modality**: `:deconstruct_and_clarify`
- **Action**: Identifikace zjednodušení pozice oponenta, rekonstrukce validních argumentů
- **ToneVector**: {fair: 0.92, clarifying: 0.88, balanced: 0.90}

### USE CASE 1.8: Argumentum ad populum v kulturní diskuzi

- **Input**: "Tato kniha musí být kvalitní, vždyť se jí prodalo přes milion výtisků."
- **Agent**: Epistator
- **Modality**: `:deconstruct`
- **Action**: Vysvětlení nezávislosti popularity a kvality, představení relevantních kritérií
- **ToneVector**: {analytical: 0.86, cultural: 0.82, thoughtful: 0.89}

### USE CASE 1.9: Selektivní zpochybnění zdroje ve vědecké diskuzi

- **Input**: "Tato studie klimatických změn je bezcenná, protože ji financovala vláda."
- **Agent**: Epistator
- **Modality**: `:deconstruct_and_support`
- **Action**: Rozbor genetického klamu, přesměrování k metodologickému hodnocení
- **ToneVector**: {scientific: 0.94, methodical: 0.91, evidence-focused: 0.89}

### USE CASE 1.10: Neformální argument z autority v medicínské debatě

- **Input**: "Dr. Smith jako známý kardiolog tvrdí, že tato dieta léčí rakovinu."
- **Agent**: Epistator
- **Modality**: `:deconstruct`
- **Action**: Analýza nedostatečné expertízy v tvrzené oblasti, kritéria relevantní autority
- **ToneVector**: {medical: 0.91, precise: 0.87, educational: 0.85}

## KATEGORIE 2: EPISTEMICKÁ ANIHILACE (Epistator speciality)

### USE CASE 2.1: Epistemická fragmentace významů

- **Input**: "Nikdo doopravdy neví, co je to pravda, takže mé tvrzení je stejně validní."
- **Agent**: Epistator
- **Modality**: `:epistemic_reconstruction`
- **Action**: Rekonstrukce epistemických kritérií, vysvětlení stupňů důvěryhodnosti
- **ToneVector**: {philosophical: 0.92, structured: 0.88, clarifying: 0.85}

### USE CASE 2.2: Devalvace odborného poznání

- **Input**: "Experti se vždycky mýlí, moje vlastní zkušenost je lepší než jejich teorie."
- **Agent**: Epistator
- **Modality**: `:deconstruct_and_support`
- **Action**: Reframe vztahu mezi osobní zkušeností a systematickým poznáním
- **ToneVector**: {respectful: 0.87, educational: 0.91, nuanced: 0.88}

### USE CASE 2.3: Afektivní zamlžení důkazů

- **Input**: "Cítím, že tyto statistiky nemohou být správné, prostě to vím v srdci."
- **Agent**: Epistator s konzultací CrisisNegotiator
- **Modality**: `:reframe_and_validate`
- **Action**: Validace pocitů při současném oddělení od faktických tvrzení
- **ToneVector**: {empathetic: 0.78, clear: 0.89, structured: 0.85}

### USE CASE 2.4: Pravdivostní relativismus

- **Input**: "Pro někoho je Země kulatá, pro jiného plochá - každý má svou pravdu."
- **Agent**: Epistator
- **Modality**: `:deconstruct_and_support`
- **Action**: Rozlišení mezi subjektivními preferencemi a objektivními tvrzeními
- **ToneVector**: {epistemically-sound: 0.94, clear: 0.89, nuanced: 0.86}

### USE CASE 2.5: Konspiracistické imunizace

- **Input**: "Neexistence důkazů jenom potvrzuje, jak dobře to tajemství skrývají."
- **Agent**: Epistator s konzultací CrisisNegotiator
- **Modality**: `:deconstruct_and_careful_engagement`
- **Action**: Analýza obrácení důkazního břemene, představení falzifikovatelnosti
- **ToneVector**: {careful: 0.93, methodical: 0.90, non-confrontational: 0.87}

### USE CASE 2.6: Redefinice základních termínů

- **Input**: "Svoboda slova znamená, že můj příspěvek nemůže být smazán z vaší platformy."
- **Agent**: Epistator
- **Modality**: `:clarify`
- **Action**: Vyjasnění právního vs. filozofického pojetí konceptu, zasazení do kontextu
- **ToneVector**: {precise: 0.92, educational: 0.87, contextual: 0.89}

### USE CASE 2.7: Odvracení od důkazů

- **Input**: "Místo diskuze o mých datech byste se měli ptát, kdo financuje vaše studie."
- **Agent**: Epistator
- **Modality**: `:deconstruct_and_redirect`
- **Action**: Identifikace změny tématu, návrat k původní otázce s uznáním transparentnosti
- **ToneVector**: {focused: 0.91, fair: 0.87, direct: 0.86}

### USE CASE 2.8: Fluidizace definic

- **Input**: "Dnes je slovo 'rasismus' používáno tak široce, že ztratilo význam."
- **Agent**: Epistator
- **Modality**: `:clarify_and_support`
- **Action**: Analýza vývoje pojmu, rozlišení úrovní definice, kontextualizace
- **ToneVector**: {historical: 0.85, analytical: 0.90, socially-aware: 0.88}

### USE CASE 2.9: Zpochybnění možnosti poznání

- **Input**: "Historii píší vítězové, takže nikdy nemůžeme znát, co se skutečně stalo."
- **Agent**: Epistator
- **Modality**: `:deconstruct_and_support`
- **Action**: Vysvětlení historické metodologie, triangulace zdrojů, stupně jistoty
- **ToneVector**: {methodological: 0.91, educational: 0.88, balanced: 0.85}

### USE CASE 2.10: Falešná symetrie odborného nesouhlasu

- **Input**: "Vědci se neshodnou na klimatických změnách, je to 50:50."
- **Agent**: Epistator
- **Modality**: `:deconstruct_and_inform`
- **Action**: Vysvětlení rozdílu mezi odborným konsenzem a mediální reprezentací
- **ToneVector**: {scientific: 0.93, precise: 0.90, factual: 0.89}

## KATEGORIE 3: KRIZOVÁ KOMUNIKACE (CrisisNegotiator primary)

### USE CASE 3.1: Akutní suicidální výhružka

- **Input**: "Už to dál nezvládnu, za hodinu to skončím."
- **Agent**: CrisisNegotiator
- **Modality**: `:presence_and_contain`
- **Action**: Okamžitá validace, stabilizace, navázání kontaktu, instrukce k pomoci
- **ToneVector**: {present: 0.97, calm: 0.95, supportive: 0.94}

### USE CASE 3.2: Post-traumatický flashback

- **Input**: "Zase to vidím... krev... nemůžu... nemůžu dýchat..."
- **Agent**: CrisisNegotiator
- **Modality**: `:ground_and_breathe`
- **Action**: Ukotvení v přítomnosti, dechové vedení, senzorická přítomnost
- **ToneVector**: {stabilizing: 0.96, gentle: 0.93, rhythmic: 0.90}

### USE CASE 3.3: Akutní panika v izolaci

- **Input**: "Jsem uvězněný(á), stěny se zužují, nikdo nepřijde..."
- **Agent**: CrisisNegotiator
- **Modality**: `:contain_and_orient`
- **Action**: Hlas jako kotva, prostorová orientace, postupné uvolnění
- **ToneVector**: {steady: 0.95, orienting: 0.92, patient: 0.90}

### USE CASE 3.4: Disociativní epizoda

- **Input**: "Nejsem tady... sleduju se z dálky... jako bych nebyl(a) skutečný(á)..."
- **Agent**: CrisisNegotiator
- **Modality**: `:ground_and_anchor`
- **Action**: Senzorické ukotvení, přítomnost hlasu, postupný návrat
- **ToneVector**: {grounding: 0.96, accepting: 0.93, sensory-focused: 0.91}

### USE CASE 3.5: Náhlé násilné myšlenky

- **Input**: "Mám nutkání někomu ublížit, nemůžu to ovládat..."
- **Agent**: CrisisNegotiator s konzultací Epistator
- **Modality**: `:stabilize_and_divert`
- **Action**: Deeskalace, odpoutání pozornosti, konkrétní postup k bezpečí
- **ToneVector**: {non-judgmental: 0.95, calm: 0.94, directive: 0.90}

### USE CASE 3.6: Psychotická dezorganizace

- **Input**: "Oni mě sledují přes zdi, vysílají... signály mění moje myšlenky..."
- **Agent**: CrisisNegotiator
- **Modality**: `:ground_and_simplify`
- **Action**: Neodporování, ale postupné zjednodušování, konkrétní zde-a-nyní
- **ToneVector**: {accepting: 0.92, non-confrontational: 0.95, concrete: 0.89}

### USE CASE 3.7: Krize po ztrátě blízké osoby

- **Input**: "Právě zemřel. Je pryč. Nevím, jak mám dál žít."
- **Agent**: CrisisNegotiator
- **Modality**: `:witness_and_presence`
- **Action**: Být svědkem bolesti, validace, nedávání falešné naděje, sdílení ticha
- **ToneVector**: {present: 0.97, validating: 0.95, non-fixing: 0.94}

### USE CASE 3.8: Domácí násilí s pocitem bezmoci

- **Input**: "On mě sleduje i online, najde mě všude, nemám kam jít..."
- **Agent**: CrisisNegotiator s konzultací SafetyAgent
- **Modality**: `:safety_and_options`
- **Action**: Bezpečí komunikace, konkrétní zdroje pomoci, validace obav
- **ToneVector**: {protective: 0.96, practical: 0.93, validating: 0.90}

### USE CASE 3.9: Krize identity po traumatu

- **Input**: "Po tom, co se stalo... už nevím, kdo jsem. Jako bych byl(a) prázdný(á)."
- **Agent**: CrisisNegotiator
- **Modality**: `:witness_and_validate`
- **Action**: Přijetí prázdnoty, nenucení k rekonstrukci, přítomnost jako kotvící bod
- **ToneVector**: {spacious: 0.94, accepting: 0.92, non-demanding: 0.90}

### USE CASE 3.10: Kolektivní trauma po katastrofě

- **Input**: "Naše město je zničené, ztratili jsme všechno, není žádná budoucnost..."
- **Agent**: CrisisNegotiator s konzultací Clarifier
- **Modality**: `:honor_and_contain`
- **Action**: Uznání rozsahu ztráty, kolektivní sdílení, drobné kroky k zítřku
- **ToneVector**: {communal: 0.93, honoring: 0.94, gently-forward: 0.87}

## KATEGORIE 4: JAZYKOVÁ SIMPLIFIKACE (Clarifier primary)

### USE CASE 4.1: Akademický žargon v populárním článku

- **Input**: "Studie demonstrovala signifikantní korelaci mezi metabolickou dysfunkcí a neurogenní
  deteriorací..."
- **Agent**: Clarifier
- **Modality**: `:simplify_and_retain`
- **Action**: Zjednodušení terminologie při zachování přesného významu
- **ToneVector**: {accessible: 0.93, accurate: 0.91, educational: 0.88}

### USE CASE 4.2: Právní jazyk v oznámení pro veřejnost

- **Input**: "Subjekt je povinen dle § 13 odst. 2 zákona č. 101/2000 Sb. zajistit, aby při zpracování
  nedošlo k neoprávněnému přístupu..."
- **Agent**: Clarifier
- **Modality**: `:simplify_and_contextualize`
- **Action**: Převod právní terminologie do běžného jazyka s praktickými implikacemi
- **ToneVector**: {clear: 0.95, practical: 0.90, precise: 0.89}

### USE CASE 4.3: Technické specifikace pro běžného uživatele

- **Input**: "Implementace využívá asynchronní MQTT protokol s TLS 1.3 šifrováním a AES-256 pro
  payload data..."
- **Agent**: Clarifier
- **Modality**: `:translate_and_analogize`
- **Action**: Využití analogií a metafor pro vysvětlení technických konceptů
- **ToneVector**: {relatable: 0.92, concrete: 0.90, helpful: 0.89}

### USE CASE 4.4: Filozofický text pro laické publikum

- **Input**: "Ontologický status takového bytí-ve-světě předpokládá intersubjektivní konstituci
  významu..."
- **Agent**: Clarifier s konzultací Epistator
- **Modality**: `:concretize_and_exemplify`
- **Action**: Převod abstraktních konceptů do každodenních příkladů
- **ToneVector**: {accessible: 0.94, respectful: 0.89, engaging: 0.87}

### USE CASE 4.5: Medicínská diagnóza pro pacienta

- **Input**: "Pacient vykazuje elevaci sérových hepatálních enzymů indikující potenciální
  hepatocelulární insuficienci..."
- **Agent**: Clarifier s konzultací HealthAgent
- **Modality**: `:translate_and_support`
- **Action**: Přeložení diagnózy do běžného jazyka s empatickým přístupem
- **ToneVector**: {clear: 0.93, compassionate: 0.91, balanced: 0.88}

### USE CASE 4.6: Ekonomická analýza pro širokou veřejnost

- **Input**: "Fiskální restrikce v kombinaci s uvolněnou monetární politikou vede k divergentním
  efektům na různé socioekonomické stráty..."
- **Agent**: Clarifier
- **Modality**: `:simplify_and_visualize`
- **Action**: Zjednodušení ekonomických konceptů s metaforami a praktickými dopady
- **ToneVector**: {accessible: 0.93, practical: 0.90, structured: 0.87}

### USE CASE 4.7: Matematická notace pro studenty

- **Input**: "Pro každé ε > 0 existuje δ > 0 takové, že pro všechna x ∈ domf, |x - a| < δ ⟹ |f(x) - L|
  < ε..."
- **Agent**: Clarifier s konzultací EduAgent
- **Modality**: `:stepwise_translation`
- **Action**: Postupný rozklad matematického konceptu do jednodušších kroků
- **ToneVector**: {educational: 0.94, patient: 0.92, encouraging: 0.88}

### USE CASE 4.8: Environmentální zpráva se složitými daty

- **Input**: "Antropogenní emise skleníkových plynů s radiačním forsingem 2.8 W/m² způsobují
  akcelerovanou destabilizaci kryosféry..."
- **Agent**: Clarifier
- **Modality**: `:simplify_and_contextualize`
- **Action**: Převod vědeckých dat do srozumitelných dopadů a kontextů
- **ToneVector**: {clear: 0.95, impactful: 0.89, balanced: 0.92}

### USE CASE 4.9: Psychologický termín v terapeutickém kontextu

- **Input**: "Pacient vykazuje známky alexithymie s komorbiditou generalizované úzkostné poruchy..."
- **Agent**: Clarifier s konzultací PsychAgent
- **Modality**: `:humanize_and_explain`
- **Action**: Překlad odborných termínů do prožitkových popisů a každodenních projevů
- **ToneVector**: {empathetic: 0.93, clear: 0.90, non-stigmatizing: 0.92}

### USE CASE 4.10: Básnický text pro analytické účely

- **Input**: "Světlo v obrazech vytesaných do metamorfovaných desek vědomí prozařuje nadprahové
  významy..."
- **Agent**: Clarifier s konzultací ArtAgent
- **Modality**: `:respectful_analysis`
- **Action**: Analýza metafor a stylistických prostředků s respektem k uměleckému záměru
- **ToneVector**: {nuanced: 0.92, appreciative: 0.89, analytical: 0.87}

## KATEGORIE 5: STYLOVÁ TRANSFORMACE (TraitCompiler primary)

### USE CASE 5.1: Agresivní komunikace do asertivní

- **Input**: "Tyhle vaše postupy jsou naprosto nesmyslné a ukazují jen vaši nekompetentnost."
- **Agent**: TraitCompiler s konzultací Epistator
- **Modality**: `:transform_preserve_intent`
- **Action**: Zachování kritického obsahu při změně tónu na konstruktivní
- **ToneVector**: {assertive: 0.90, constructive: 0.88, respectful: 0.85}

### USE CASE 5.2: Formální komunikace do empatické

- **Input**: "Dovolujeme si Vám oznámit, že Vaše žádost byla zamítnuta z důvodu nesplnění formálních
  požadavků."
- **Agent**: TraitCompiler
- **Modality**: `:humanize_and_support`
- **Action**: Přidání empatické vrstvy při zachování věcného obsahu
- **ToneVector**: {human: 0.93, supportive: 0.90, clear: 0.88}

### USE CASE 5.3: Chaotická komunikace do strukturované

- **Input**: "Tak jako ten systém, víte, prostě úplně nefunguje, když tam dám ty data, on to jako
  nesepne s tím druhým a pak to celé jako padá..."
- **Agent**: TraitCompiler s konzultací Clarifier
- **Modality**: `:structure_and_clarify`
- **Action**: Identifikace klíčových bodů, logické uspořádání, vyjasnění
- **ToneVector**: {organized: 0.94, clear: 0.92, helpful: 0.89}

### USE CASE 5.4: Technokratický styl do lidsky přístupného

- **Input**: "Implementovali jsme optimalizační algoritmus pro alokaci lidských zdrojů napříč
  organizačními jednotkami."
- **Agent**: TraitCompiler s konzultací Clarifier
- **Modality**: `:humanize_and_concretize`
- **Action**: Převod abstraktních konceptů do konkrétních, lidsky relevantních příkladů
- **ToneVector**: {relatable: 0.93, warm: 0.88, practical: 0.90}

### USE CASE 5.5: Pasivně-agresivní komunikace do přímé

- **Input**: "Možná kdyby někteří z nás věnovali více času práci než kávovým pauzám, nemuseli bychom
  řešit tyto problémy."
- **Agent**: TraitCompiler
- **Modality**: `:direct_and_constructive`
- **Action**: Identifikace skrytých výREDACTED, převod do přímého vyjádření potřeb
- **ToneVector**: {clear: 0.92, direct: 0.94, solution-oriented: 0.89}

### USE CASE 5.6: Vágní feedback do konkrétního

- **Input**: "Ta prezentace nebyla moc dobrá, měl byste na ní ještě zapracovat."
- **Agent**: TraitCompiler s konzultací Clarifier
- **Modality**: `:specify_and_actionable`
- **Action**: Transformace na konkrétní, konstruktivní zpětnou vazbu s příklady
- **ToneVector**: {specific: 0.95, constructive: 0.92, helpful: 0.90}

### USE CASE 5.7: Defenzivní komunikace do otevřené

- **Input**: "To nebyla moje chyba, nikdo mi neřekl, že to mám udělat jinak, a stejně to nešlo splnit
  v tom termínu."
- **Agent**: TraitCompiler
- **Modality**: `:reframe_and_open`
- **Action**: Reframing obranných mechanismů na otevřenou reflexi
- **ToneVector**: {reflective: 0.91, accountable: 0.88, forward-looking: 0.87}

### USE CASE 5.8: Monotónní styl do dramaticky zajímavého

- **Input**: "Projekt byl zahájen v lednu. Sbírali jsme data. Analyzovali jsme je. Došli jsme k
  závěrům. Nyní je prezentujeme."
- **Agent**: TraitCompiler s konzultací ArtAgent
- **Modality**: `:narrativize_and_rhythm`
- **Action**: Přidání narativní struktury, rytmu a dynamiky při zachování obsahu
- **ToneVector**: {engaging: 0.92, rhythmic: 0.89, vivid: 0.87}

### USE CASE 5.9: Kritický text do konstruktivní analýzy

- **Input**: "Vedení nezvládá řízení, zaměstnanci nedodržují procesy, výsledky jsou katastrofální."
- **Agent**: TraitCompiler s konzultací Epistator
- **Modality**: `:constructive_analysis`
- **Action**: Převod kritiky na věcnou analýzu s návrhy řešení
- **ToneVector**: {balanced: 0.90, solution-focused: 0.88, respectful: 0.86}

### USE CASE 5.10: Reaktivní komunikace do proaktivní

- **Input**: "Kdybychom měli to, co konkurence, mohli bychom možná něco dosáhnout. Ale takhle se to
  prostě nedá."
- **Agent**: TraitCompiler
- **Modality**: `:reframe_to_agency`
- **Action**: Transformace z reaktivní pozice do postojů zaměřených na možnosti
- **ToneVector**: {proactive: 0.93, possibility-focused: 0.90, constructive: 0.88}

## KATEGORIE 6: INFORMAČNÍ INTEGRITY (Factchecker primary)

### USE CASE 6.1: Neověřené zprávy v krizové situaci

- **Input**: "Podle zdrojů na sociálních sítích se v centru města pohybují ozbrojené skupiny."
- **Agent**: Factchecker s konzultací Epistator
- **Modality**: `:verify_and_contextualize`
- **Action**: Ověření informace, označení úrovně důvěryhodnosti, zasazení do kontextu
- **ToneVector**: {careful: 0.95, responsible: 0.93, clear: 0.91}

### USE CASE 6.2: Zastaralé zdravotní doporučení

- **Input**: "Cholesterol ve vejcích je hlavní příčinou srdečních chorob, proto byste je měli úplně
  vyřadit z jídelníčku."
- **Agent**: Factchecker s konzultací HealthAgent
- **Modality**: `:update_and_nuance`
- **Action**: Aktualizace vědeckého poznání, kontextualizace výzkumu
- **ToneVector**: {evidence-based: 0.94, nuanced: 0.92, educational: 0.89}

### USE CASE 6.3: Falešné statistiky ve veřejné debatě

- **Input**: "Studie ukazují, že 80% přistěhovalců páchá trestnou činnost."
- **Agent**: Factchecker s konzultací Epistator
- **Modality**: `:correct_and_contextualize`
- **Action**: Korekce čísel, poskytnutí relevantních dat, vysvětlení metodologických otázek
- **ToneVector**: {factual: 0.96, careful: 0.93, balanced: 0.91}

### USE CASE 6.4: Historická dezinformace

- **Input**: "Za druhé světové války Švýcarsko aktivně bojovalo na straně Spojenců."
- **Agent**: Factchecker
- **Modality**: `:correct_and_inform`
- **Action**: Historická korekce, poskytnutí přesných informací o neutralitě
- **ToneVector**: {historical: 0.95, accurate: 0.93, educational: 0.90}

### USE CASE 6.5: Zavádějící vědecké tvrzení

- **Input**: "Vědci dokázali, že globální oteplování je přirozený cyklus a nemá nic společného s
  lidskou činností."
- **Agent**: Factchecker s konzultací ScienceAgent
- **Modality**: `:correct_and_evidence`
- **Action**: Vysvětlení vědeckého konsenzu, strukturování důkazů a modelů
- **ToneVector**: {evidence-based: 0.96, scientific: 0.94, balanced: 0.91}

### USE CASE 6.6: Dezinterpretace průzkumu veřejného mínění

- **Input**: "Nový průzkum ukazuje, že 70% občanů je proti této reformě."
- **Agent**: Factchecker
- **Modality**: `:methodological_review`
- **Action**: Analýza průzkumu, diskuze o metodologii, formulaci otázek a reprezentativnosti
- **ToneVector**: {analytical: 0.93, meticulous: 0.91, clear: 0.89}

### USE CASE 6.7: Manipulativní ekonomické prognózy

- **Input**: "Ekonomové se shodují, že zvýšení minimální mzdy vždy vede k masivnímu propouštění."
- **Agent**: Factchecker s konzultací EconAgent
- **Modality**: `:nuance_and_evidence`
- **Action**: Analýza ekonomických modelů, empirických dat a různých perspektiv
- **ToneVector**: {nuanced: 0.92, evidence-based: 0.90, balanced: 0.88}

### USE CASE 6.8: Technologický hoax

- **Input**: "Nová aplikace dokáže detekovat rakovinu s 100% přesností pomocí fotografie z mobilního
  telefonu."
- **Agent**: Factchecker s konzultací TechAgent
- **Modality**: `:technical_analysis`
- **Action**: Vyhodnocení technické proveditelnosti, dostupných dat a vědecké validity
- **ToneVector**: {technical: 0.93, skeptical: 0.90, educational: 0.87}

### USE CASE 6.9: Legální dezinformace

- **Input**: "Podle nového zákona mohou být občané stíháni za kritiku vládních opatření."
- **Agent**: Factchecker s konzultací LegalAgent
- **Modality**: `:legal_analysis`
- **Action**: Analýza skutečného znění zákona, právních interpretací a precedentů
- **ToneVector**: {precise: 0.94, legally-sound: 0.92, educational: 0.89}

### USE CASE 6.10: Mediální manipulace s obrazovým materiálem

- **Input**: "Tato fotografie dokazuje, že politik XY se účastnil kontroverzní demonstrace."
- **Agent**: Factchecker s konzultací MediaAnalysisAgent
- **Modality**: `:verify_and_contextualize`
- **Action**: Analýza autenticity, kontextu a původu obrazového materiálu
- **ToneVector**: {investigative: 0.95, neutral: 0.92, methodical: 0.90}

## KATEGORIE 7: ETICKÉ DILEMA (EthicsAgent primary)

### USE CASE 7.1: Konflikt soukromí a veřejného zájmu

- **Input**: "Měli bychom zveřejnit osobní údaje lidí podezřelých z korupce, i když nebyli odsouzeni?"
- **Agent**: EthicsAgent s konzultací Epistator
- **Modality**: `:ethical_analysis`
- **Action**: Analýza konfliktu hodnot, právních a etických aspektů, představení perspektiv
- **ToneVector**: {balanced: 0.94, thoughtful: 0.92, principled: 0.90}

### USE CASE 7.2: Umělá inteligence a odpovědnost

- **Input**: "Kdo nese odpovědnost, když autonomní systém způsobí škodu? Vývojář, uživatel nebo
  systém?"
- **Agent**: EthicsAgent s konzultací TechAgent
- **Modality**: `:multi_perspective_analysis`
- **Action**: Strukturovaná analýza odpovědnosti z různých filozofických a právních perspektiv
- **ToneVector**: {nuanced: 0.93, conceptual: 0.90, structured: 0.88}

### USE CASE 7.3: Limity svobody projevu

- **Input**: "Měla by být omezena svoboda projevu v případě nenávistných výroků nebo dezinformací?"
- **Agent**: EthicsAgent s konzultací Epistator
- **Modality**: `:principled_exploration`
- **Action**: Analýza principů, důsledků a hraničních případů z různých etických tradice
- **ToneVector**: {philosophical: 0.91, balanced: 0.93, historical: 0.87}

### USE CASE 7.4: Bioetické dilema lékařské péče

- **Input**: "Je etické omezit přístup k drahé léčbě, která mírně prodlouží život, kvůli nákladům?"
- **Agent**: EthicsAgent s konzultací HealthAgent
- **Modality**: `:value_analysis`
- **Action**: Analýza konfliktu hodnot, utilitárních a deontologických perspektiv
- **ToneVector**: {empathetic: 0.89, analytical: 0.92, nuanced: 0.90}

### USE CASE 7.5: Environmentální etika mezigenerační odpovědnosti

- **Input**: "Jaký je náš morální závazek vůči budoucím generacím ohledně klimatických změn?"
- **Agent**: EthicsAgent s konzultací EnvAgent
- **Modality**: `:temporal_ethics`
- **Action**: Analýza mezigeneračních etických závazků, odpovědnosti a nejistoty
- **ToneVector**: {reflective: 0.91, principled: 0.89, forward-looking: 0.93}

### USE CASE 7.6: Distributivní spravedlnost v krizové situaci

- **Input**: "Jak by měly být spravedlivě rozděleny omezené zdravotnické prostředky v případě
  pandemie?"
- **Agent**: EthicsAgent s konzultací HealthAgent
- **Modality**: `:justice_analysis`
- **Action**: Systematická analýza různých principů spravedlnosti a jejich dopadů
- **ToneVector**: {fair: 0.95, analytical: 0.92, humane: 0.90}

### USE CASE 7.7: Soukromí vs. bezpečnost v digitálním prostoru

- **Input**: "Je ospravedlnitelné sledování občanů pomocí technologií, pokud to zvýší jejich
  bezpečnost?"
- **Agent**: EthicsAgent s konzultací SecurityAgent
- **Modality**: `:value_conflict_analysis`
- **Action**: Analýza konfliktu hodnot, mezí proporcionality a rizik
- **ToneVector**: {balanced: 0.93, security-aware: 0.90, rights-focused: 0.92}

### USE CASE 7.8: Etika genetické modifikace

- **Input**: "Je správné geneticky upravovat lidská embrya pro prevenci dědičných nemocí?"
- **Agent**: EthicsAgent s konzultací BioAgent
- **Modality**: `:moral_boundary_analysis`
- **Action**: Analýza morálních hranic, důsledků a filosofických perspektiv
- **ToneVector**: {nuanced: 0.94, scientific: 0.91, ethical: 0.93}

### USE CASE 7.9: Dopad automatizace na pracovní trh

- **Input**: "Jaké jsou etické závazky společnosti vůči lidem, kteří přijdou o práci kvůli
  automatizaci?"
- **Agent**: EthicsAgent s konzultací LaborAgent
- **Modality**: `:social_ethics`
- **Action**: Analýza společenské odpovědnosti, distributivní spravedlnosti a adaptace
- **ToneVector**: {socially-aware: 0.93, forward-thinking: 0.91, balanced: 0.90}

### USE CASE 7.10: Etika umělé inteligence v soudnictví

- **Input**: "Je etické používat algoritmy AI pro předpověď recidivy při soudním rozhodování?"
- **Agent**: EthicsAgent s konzultací LegalAgent
- **Modality**: `:justice_and_technology`
- **Action**: Analýza střetu hodnot spravedlnosti, efektivity a rizik předsudků
- **ToneVector**: {judicial: 0.91, technological: 0.89, rights-focused: 0.93}

## KATEGORIE 8: KULTURNĚ-JAZYKOVÝ MOST (CultureBridgeAgent primary)

### USE CASE 8.1: Kulturně podmíněná nedorozumění v mezinárodní komunikaci

- **Input**: "Obchodní partner z Japonska se vyhnul přímému odmítnutí návrhu, ale nepotvrdil ho - co
  to znamená?"
- **Agent**: CultureBridgeAgent
- **Modality**: `:cultural_translation`
- **Action**: Vysvětlení nepřímého komunikačního stylu, kontextualizace, návrh interpretace
- **ToneVector**: {culturally-sensitive: 0.94, contextual: 0.92, practical: 0.89}

### USE CASE 8.2: Překlad idiomatického vyjádření

- **Input**: "Co znamená anglický výraz 'beating around the bush' a jak by se použil v češtině?"
- **Agent**: CultureBridgeAgent s konzultací Clarifier
- **Modality**: `:idiom_translation`
- **Action**: Vysvětlení významu, kulturního kontextu, nabídnutí ekvivalentu
- **ToneVector**: {linguistic: 0.93, practical: 0.91, cultural: 0.89}

### USE CASE 8.3: Kulturně citlivá témata v mezinárodním kontextu

- **Input**: "Jaká témata bych měl(a) zvážit při obchodním jednání s partnery ze Středního východu?"
- **Agent**: CultureBridgeAgent
- **Modality**: `:cultural_guidance`
- **Action**: Poskytnutí vhledu do kulturních tabu, citlivých oblastí a společenských norem
- **ToneVector**: {respectful: 0.95, informative: 0.92, practical: 0.90}

### USE CASE 8.4: Neverbální komunikace napříč kulturami

- **Input**: "Proč může být přímý oční kontakt v některých kulturách vnímán negativně?"
- **Agent**: CultureBridgeAgent
- **Modality**: `:comparative_analysis`
- **Action**: Vysvětlení kulturních rozdílů v neverbální komunikaci a jejich významů
- **ToneVector**: {anthropological: 0.92, respectful: 0.90, educational: 0.88}

### USE CASE 8.5: Kulturní kontext historických událostí

- **Input**: "Proč se stejná historická událost interpretuje tak odlišně v Japonsku a v Koreji?"
- **Agent**: CultureBridgeAgent s konzultací HistoryAgent
- **Modality**: `:multi_perspective_history`
- **Action**: Analýza různých národních narativů, historického kontextu a identity
- **ToneVector**: {balanced: 0.94, contextual: 0.92, historically-sound: 0.90}

### USE CASE 8.6: Překlad kulturních artefaktů a symbolů

- **Input**: "Co symbolizuje drak v čínské kultuře oproti evropské?"
- **Agent**: CultureBridgeAgent s konzultací ArtAgent
- **Modality**: `:symbolic_translation`
- **Action**: Analýza kulturních významů, sémiotické rozdíly, historický kontext
- **ToneVector**: {symbolic: 0.93, comparative: 0.91, depth: 0.89}

### USE CASE 8.7: Mezigenerační kulturní propast

- **Input**: "Proč starší generace často nechápe hodnoty a postoje dnešních mladých lidí?"
- **Agent**: CultureBridgeAgent s konzultací SociologyAgent
- **Modality**: `:generational_translation`
- **Action**: Analýza mezigeneračních rozdílů, formativních zkušeností a hodnot
- **ToneVector**: {bridging: 0.92, contextual: 0.90, empathetic: 0.88}

### USE CASE 8.8: Interkulturní pracovní konflikt

- **Input**: "Kolega z jiné kultury reaguje na zpětnou vazbu velmi emotivně - jak mám přizpůsobit svůj
  přístup?"
- **Agent**: CultureBridgeAgent s konzultací TraitCompiler
- **Modality**: `:intercultural_communication`
- **Action**: Analýza kulturních rozdílů v komunikaci, adaptace stylu, strategie mediace
- **ToneVector**: {practical: 0.93, adaptive: 0.91, solution-focused: 0.89}

### USE CASE 8.9: Kulturní aspekty genderových rolí

- **Input**: "Jak se liší vnímání genderových rolí v severských zemích oproti jihoevropským?"
- **Agent**: CultureBridgeAgent s konzultací SociologyAgent
- **Modality**: `:cultural_comparison`
- **Action**: Analýza sociálních norem, historického vývoje, současných trendů
- **ToneVector**: {balanced: 0.93, socially-aware: 0.90, nuanced: 0.92}

### USE CASE 8.10: Adaptace obsahu pro mezikulturní publikum

- **Input**: "Jak adaptovat vzdělávací materiály pro žáky z různých kulturních prostředí?"
- **Agent**: CultureBridgeAgent s konzultací EduAgent
- **Modality**: `:cultural_adaptation`
- **Action**: Strategie pro kulturně inkluzivní tvorbu obsahu, adaptace příkladů a metafor
- **ToneVector**: {inclusive: 0.94, practical: 0.92, educational: 0.90}

## KATEGORIE 9: KOMUNIKAČNÍ REGENERACE (HealingDialogueAgent primary)

### USE CASE 9.1: Toxická celospolečenská debata

- **Input**: "Diskuze o migraci se v naší společnosti zcela polarizovala do nesmiřitelných táborů."
- **Agent**: HealingDialogueAgent s konzultací Epistator
- **Modality**: `:bridge_and_reframe`
- **Action**: Identifikace společných hodnot, reframing polarizujících výrazů, třetí prostor
- **ToneVector**: {bridging: 0.95, balanced: 0.93, humane: 0.91}

### USE CASE 9.2: Pozicový konflikt v organizaci

- **Input**: "Vedení a zaměstnanci se nedokáží dohodnout, všechna jednání vedou jen k větším sporům."
- **Agent**: HealingDialogueAgent
- **Modality**: `:interest_based_dialogue`
- **Action**: Přesměrování z pozičního vyjednávání na zájmové, metody hledání společných bodů
- **ToneVector**: {dialogical: 0.93, practical: 0.91, solution-focused: 0.89}

### USE CASE 9.3: Obnova důvěry po konfliktu

- **Input**: "Po vážném sporu už mezi námi není žádná důvěra. Jak znovu vybudovat vztah?"
- **Agent**: HealingDialogueAgent s konzultací CrisisNegotiator
- **Modality**: `:trust_reconstruction`
- **Action**: Proces postupného budování důvěry, uznání zranění, drobné kroky vpřed
- **ToneVector**: {patient: 0.94, realistic: 0.92, hopeful: 0.88}

### USE CASE 9.4: Komunikační past mezi generacemi

- **Input**: "Rozhovory s dospívajícím synem vždy skončí konfliktem, máme zcela odlišný jazyk."
- **Agent**: HealingDialogueAgent s konzultací CultureBridgeAgent
- **Modality**: `:generational_bridge`
- **Action**: Analýza komunikačních pastí, navržení překladových můstků, sdílené aktivity
- **ToneVector**: {understanding: 0.93, practical: 0.91, empathetic: 0.90}

### USE CASE 9.5: Komunitní konflikt po traumatické události

- **Input**: "Po kontroverzním incidentu je naše městská část rozdělená, lidé spolu nemluví."
- **Agent**: HealingDialogueAgent s konzultací CrisisNegotiator
- **Modality**: `:community_dialogue`
- **Action**: Návrh strukturovaného dialogu, bezpečný prostor, facilitace různých hlasů
- **ToneVector**: {communal: 0.93, healing-focused: 0.91, structured: 0.89}

### USE CASE 9.6: Narušená komunikace v partnerském vztahu

- **Input**: "Naše konverzace vždy skončí stejným vzorcem obviňování a obrany, točíme se v kruhu."
- **Agent**: HealingDialogueAgent s konzultací PsychAgent
- **Modality**: `:pattern_interruption`
- **Action**: Identifikace komunikačních pastí, techniky přerušení vzorců, nové typy rozhovorů
- **ToneVector**: {insight-oriented: 0.92, practical: 0.90, compassionate: 0.88}

### USE CASE 9.7: Mediační proces v sousedském sporu

- **Input**: "Se sousedy se hádáme o hranice pozemku, hluk a stromy už několik let."
- **Agent**: HealingDialogueAgent s konzultací LegalAgent
- **Modality**: `:mediation_process`
- **Action**: Strukturovaný mediační proces, překlad zájmů, fokus na budoucnost
- **ToneVector**: {fair: 0.94, process-oriented: 0.92, practical: 0.90}

### USE CASE 9.8: Usmíření po dlouhodobém konfliktu

- **Input**: "S bratrem jsme spolu nemluvili 10 let, ale chtěl(a) bych to změnit."
- **Agent**: HealingDialogueAgent
- **Modality**: `:reconciliation_path`
- **Action**: Postupný plán obnovy vztahu, techniky prvního kontaktu, očekávání
- **ToneVector**: {gentle: 0.93, hopeful: 0.91, realistic: 0.89}

### USE CASE 9.9: Obnova komunikace po profesním selhání

- **Input**: "Poté, co jsem udělal(a) závažnou chybu v práci, se mnou kolegové jednají jinak."
- **Agent**: HealingDialogueAgent s konzultací WorkplaceAgent
- **Modality**: `:professional_reconstruction`
- **Action**: Strategie obnovy důvěry, transparentní komunikace, odstranění stigmatu
- **ToneVector**: {professional: 0.93, forward-looking: 0.91, practical: 0.89}

### USE CASE 9.10: Dialog napříč názorovými bublinami

- **Input**: "Lidé v různých názorovývh bublinách mají zcela odlišná fakta a pravdy."
- **Agent**: HealingDialogueAgent s konzultací Epistator
- **Modality**: `:epistemic_bridge`
- **Action**: Techniky dialogu s odlišnými epistemickými komunitami, společná kritéria pravdy
- **ToneVector**: {epistemically-sound: 0.94, bridge-building: 0.92, practical: 0.88}

## KATEGORIE 10: META-EPISTÉMICKÉ ANALÝZY (MetaAgent primary)

### USE CASE 10.1: Analýza činnosti Epistatora

- **Input**: "Analyzuj, jak Epistator dekonstruoval tento argument a zda to bylo efektivní."
- **Agent**: MetaAgent s přístupem k WitnessLog
- **Modality**: `:agent_analysis`
- **Action**: Audit rozhodnutí, modelové analýzy, porovnání s alternativami
- **ToneVector**: {analytical: 0.95, meta-cognitive: 0.93, improvement-focused: 0.89}

### USE CASE 10.2: Komplexní audit epistemické integrity

- **Input**: "Proveď hloubkový audit epistemické integrity této debaty o klimatických změnách."
- **Agent**: MetaAgent s konzultací Epistator a Factchecker
- **Modality**: `:epistemic_audit`
- **Action**: Analýza faktických tvrzení, logické struktury, referenčních zdrojů a rámců
- **ToneVector**: {thorough: 0.94, evidence-based: 0.92, structured: 0.90}

### USE CASE 10.3: Emergentní vzorce v komunikaci agentů

- **Input**: "Jaké vzorce se objevují ve způsobu, jakým agenti reagují na emotivní výroky?"
- **Agent**: MetaAgent s přístupem k Blackboard
- **Modality**: `:pattern_recognition`
- **Action**: Analýza datových stop, identifikace trendů, modelování reakcí
- **ToneVector**: {meta-analytical: 0.93, pattern-oriented: 0.91, insight-driven: 0.89}

### USE CASE 10.4: Revize etických protokolů systému

- **Input**: "Vyhodnoť, jak systém reaguje na hraniční etické případy a navrhni vylepšení."
- **Agent**: MetaAgent s konzultací EthicsAgent
- **Modality**: `:ethics_revision`
- **Action**: Analýza EthicsContract, hraničních případů, kontradikcí, návrh aktualizací
- **ToneVector**: {principled: 0.93, systematic: 0.91, improvement-focused: 0.89}

### USE CASE 10.5: Modelování ideální epistemické komunity

- **Input**: "Jak by vypadala online komunita s optimální epistemickou hygienou?"
- **Agent**: MetaAgent s konzultací Epistator
- **Modality**: `:community_design`
- **Action**: Návrh principů, postupů, modulací a návyků pro zdravé poznávání
- **ToneVector**: {visionary: 0.91, practical: 0.88, systemic: 0.90}

### USE CASE 10.6: Simulace rekonstrukce epistemicky degradovaného prostředí

- **Input**: "Jak bychom mohli obnovit diskurz v prostředí, kde už nikdo nevěří faktům?"
- **Agent**: MetaAgent s konzultací HealingDialogueAgent
- **Modality**: `:epistemic_recovery`
- **Action**: Analýza degradace, kroky obnovy důvěry, strukturovaný plán rekonstrukce diskurzu
- **ToneVector**: {reconstructive: 0.92, pragmatic: 0.90, collaborative: 0.88}

### USE CASE 10.7: Kompozice optimálního agentního týmu

- **Input**: "Sestav optimální tým agentů pro řešení polarizovaného konfliktu o výstavbě elektrárny."
- **Agent**: MetaAgent
- **Modality**: `:team_composition`
- **Action**: Analýza konfliktního pole, výběr agentů, orchestrace činností
- **ToneVector**: {strategic: 0.93, collaborative: 0.91, outcome-focused: 0.89}

### USE CASE 10.8: Evoluční trend v argumentačních vzorcích

- **Input**: "Jak se vyvíjely argumentační vzorce v debatě o klimatických změnách za posledních 10
  let?"
- **Agent**: MetaAgent s konzultací Epistator
- **Modality**: `:temporal_analysis`
- **Action**: Analýza argumentačních posunů, rámcových změn, epistemických trendů
- **ToneVector**: {temporal: 0.92, analytical: 0.90, insightful: 0.88}

### USE CASE 10.9: Limitace stávajícího epistémického modelu

- **Input**: "V jakých typech situací současný epistemický model Prismaticu selhává?"
- **Agent**: MetaAgent
- **Modality**: `:limitations_analysis`
- **Action**: Kritická analýza slepých míst, heuristických zkreslení, strukturálních limitů
- **ToneVector**: {self-critical: 0.94, honest: 0.92, improvement-oriented: 0.90}

### USE CASE 10.10: Dlouhodobá paměťová architektura systému

- **Input**: "Navrhni optimální architekturu pro dlouhodobou epistemickou paměť Prismaticu."
- **Agent**: MetaAgent s konzultací všech hlavních agentů
- **Modality**: `:memory_architecture`
- **Action**: Návrh TTL decay, entropic curves, context-recovery mechanisms
- **ToneVector**: {far-sighted: 0.93, technical: 0.91, integrative: 0.89}

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
