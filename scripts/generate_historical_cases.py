#!/usr/bin/env python3
"""Generate 40 historical EA case analysis articles.

Output: apps/prismatic_web/priv/content/kompendium/historical-cases/{slug}.md
Format: Czech historiographical scholarly tone, 600-900 words, 10 sections.
"""

import os
from pathlib import Path

OUTPUT_DIR = Path("/Users/korczis/dev/prismatic-platform/apps/prismatic_web/priv/content/kompendium/historical-cases")
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

# (slug, weight, title, period, region, regime/group, summary_thesis, ea_codes, key_phases, populations, detection, longterm)
CASES = [
    # ===== TOTALITARIAN REGIMES (10) =====
    (
        "1-stalinist-show-trials", 1, "Stalinske ukazkove procesy",
        "1936-1938", "Sovetsky svaz",
        "Stalinsky bolsevicky aparat (NKVD, Vyshinski)",
        "Stalinske ukazkove procesy (Velka cistka) systematicky destruovaly epistemickou autonomii skrze nucena priznani, kolektivni denuncace a verejne rituály sebekritiky. Obvineni internalizovali sve provineni az do bodu, kdy zradili vlastni minulou identitu — klasicky pripad terminalni epistemicke kapitulace.",
        ["EA-1.1.1", "EA-1.3.1", "EA-1.4.2", "EA-1.6.1", "EA-2.1", "EA-2.3", "EA-3.1"],
        [("Inicialni izolace", "tydny 1-4", "Zatceni, izolace od rodiny, deprivace spanku"),
         ("Strukturalni rozklad", "mesice 1-6", "Konfrontace s 'duakzy' (smyslenymi i prawymi)"),
         ("Nucene priznani", "mesice 6-12", "Prijeti vykonstruovaneho narativu"),
         ("Verejny ritual", "den souzeni", "Ukazkovy proces s kolektivnim svedectvim"),
         ("Likvidace", "po souzeni", "Poprava nebo gulag")],
        "Stara bolsevicka elita (Bucharin, Zinovjev, Kamenev), vojensti velitele (Tuchacevskij), inteligence, technicka kadr",
        "Detekce v dobe procesu byla prakticky nemozna kvuli totalni informacni kontrole. Po Chruscovove tajnem projevu (1956) zacala postupna rekonstrukce historickeho zaznamu.",
        "Generacni traumatizace, hluboka kulturni nedovera vuci institucim, post-totalitni kognitivni rezidua, ktera pretrvavaji v post-sovetskem prostoru dodnes."
    ),
    (
        "2-maoist-cultural-revolution", 2, "Maoisticka kulturni revoluce",
        "1966-1976", "Cinska lidova republika",
        "Mao Ce-tungova frakce (Cervene gardy, Banda ctyr)",
        "Kulturni revoluce predstavovala masivni epistemicidalni operaci proti 'Ctyrem starym' (stara mysleni, kultura, zvyky, navyky). Skrze 'sezeni boje' (douzheng), verejne ponizovani a sebekritiku byla destruovana cela vrstva intelektualu, ucitelu a starsich kadru.",
        ["EA-1.1.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.2", "EA-1.6.1", "EA-2.2", "EA-2.3"],
        [("Mobilizace", "1966", "Mao spousti revoluci, formovani Cervenych gard"),
         ("Sezeni boje", "1966-1968", "Verejne ponizovani 'kontrarevolucionaru'"),
         ("Posilani na venkov", "1968-1976", "Mladez 'k rolnikum k uceni'"),
         ("Vrcholna fanaze", "1969-1971", "Hlubinne ideologicke cisteni"),
         ("Pad", "1976", "Smrt Maa, zatceni Bandy ctyr")],
        "Universitni profesori, ucitele, autori, nabozenstvi, etnicke mensiny (Tibetane, Mongolove), strankove kadry minule generace",
        "Detekce probehla az s Deng Xiaoping epoch (po 1978). Kulturni revoluce byla oficialne prohlasena za 'omyl', ale plna historicka rekonstrukce zustava omezena.",
        "Ztracena generace ('shidai'), kolektivni trauma, destrukce kulturniho dedictvi, hluboka skepse vuci ideologickym mobilizacim, generacni prerusení predani znalosti."
    ),
    (
        "3-khmer-rouge-thought-reform", 3, "Khmerska Ruda 'reforma mysleni'",
        "1975-1979", "Demokraticka Kambodza",
        "Khmerska Ruda (Pol Pot, Angkar)",
        "Pol Potuv rezim Angkar (Organizace) provedl jednu z nejintenzivnejsich epistemicidalnich kampani v historii. 'Novi lide' (mestsky obyvatele) byli vysidleni do venkovskeho otroctvi, kde byli systematicky prevychovavani skrze hlad, praci a teror. Smrt cca 1.7-2.2 milionu osob (cca 25% populace).",
        ["EA-1.1.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.2", "EA-2.1", "EA-2.3", "EA-3.1"],
        [("Vyhnani z mest", "duben 1975", "Evakuace Phnom Penhu za 3 dny"),
         ("Klasifikace", "1975", "'Stari lide' vs. 'Novi lide'"),
         ("Polni prevychova", "1975-1978", "Praci, hlad, izolace"),
         ("Cisteni vlastnich rad", "1977-1978", "Detentni centrum S-21 (Tuol Sleng)"),
         ("Pad", "1979", "Vietnamska invaze")],
        "Mestsky obyvatelstvo, vzdelanci (zabijeni za nositelske bryle), buddhisti mnisi, etnicky Vietnamci, Cinane, Cami",
        "Mezinarodni detekce probehla az po vietnamske invazi (1979). Sveto se omluvilo opozdene; tribunal (ECCC) zacal az 2006.",
        "Prerusene generacni predani, masova traumatizace, post-genocidalni kognitivni rezidua, hluboke kulturni jizvy v cele kambodzske spolecnosti."
    ),
    (
        "4-north-korean-juche", 4, "Severokorejska doktrina Juche",
        "1948-soucasnost", "KLDR",
        "Kim dynastie (Kim Il-sung, Kim Jong-il, Kim Jong-un)",
        "Doktrina Juche ('sobestacnost') predstavuje nejdele trvajici totalitni epistemicky system v moderni dobe. Kombinace izolace, kultu osobnosti, songbun klasifikace, kazdetydenni sebekritiky (saenghwal chonghwa) a kolektivni odpovednosti (yeonjwaje) tvori uzavreny epistemicky system.",
        ["EA-1.1.1", "EA-1.3.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.2", "EA-1.6.1", "EA-2.1", "EA-2.3"],
        [("Etablovani", "1948-1953", "Sovetska podpora, vyhladovani konkurence"),
         ("Doktrinalni konsolidace", "1955-1972", "Kim Il-sungova 'Juche' jako oficialni ideologie"),
         ("Generacni predaní", "1972-1994", "Kim Jong-il jako nasledník"),
         ("Hladomory", "1994-1998", "Arduous March, smrt 600K-3M osob"),
         ("Soucasnost", "2011-", "Kim Jong-un, jaderny program, partial info leak")],
        "Cele obyvatelstvo (~26M), zvlastni vrstvy: 'osvedceni', 'kolisajici', 'neprátelske' (songbun systém)",
        "Detekce z vnejsku skrze prebehlik, satellite imagery, severokorejstí útěkářiov svedectvi. Zevnitr je detekce extremne nebezpecna.",
        "Pretrvavajici totalitni system, generacni traumatizace, masove podvyziva s neurologickymi nasledky, post-DPRK rekonstrukce u prebehliku trva 5-15 let."
    ),
    (
        "5-east-german-zersetzung", 5, "Vychodonemecky Zersetzung Stasi",
        "1976-1989", "NDR (Vychodne Nemecko)",
        "Stasi (Ministerstvo statni bezpecnosti)",
        "Zersetzung ('rozklad') byl systematicky tajny program psychologicke destrukce opozicniku. Na rozdil od fyzickeho násilí Stasi pouzival jemne psychologicke operace: rozsireni klamú, manipulace vztahu, gaslighting, anonymni hrozby — to vse s cilem epistemicke destabilizace cilove osoby bez jejiho vedomi o zdroji.",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.4.2", "EA-1.5.2", "EA-2.2"],
        [("Identifikace cile", "tydny 1-4", "Vyber 'subverze', sestava operacniho planu"),
         ("Pripravna fáze", "mesice 1-3", "Sber zpráv, identifikace zranitelnosti"),
         ("Aktivni Zersetzung", "mesice 3-24", "Anonymni dopisy, rozšiření klamu, manipulace zaměstnání, vstup do bytu"),
         ("Konsolidace", "mesice 24-60", "Cíl ztrácí psychickou stabilitu, izolaci"),
         ("Pad rezimu", "1989", "Otevreni archivu Stasi po revoluci")],
        "Disidenti, umelci, pisar, evangelictí farare, environmentální aktivisté, mladi punkove, ti, kdo zadali emigraci",
        "Detekce probehla az po pádu zdi (1989) skrze archivy Stasi. Tisíce obetí ziskalo pristup ke svym osobnim spisum (Akteneinsicht).",
        "Trvalé psychologicke jizvy, betrayal trauma (zjiseni, ze blízci byli IM = Inoffizieller Mitarbeiter), generacni nedovera. Vyzkum naznacuje vyssi míru deprese, suicide a CPTSD u Zersetzung obetí."
    ),
    (
        "6-czechoslovak-normalizace", 6, "Ceskoslovenska normalizace",
        "1969-1989", "CSSR",
        "KSC (Husakovo vedeni, StB)",
        "Husakova normalizace po srpnu 1968 byla jemnejší, ale dlouhodobá a hluboce destruktivní epistemická operace. Skrze ekonomické a profesní sankce, prověrky (1970), cenzuru, sebekritiky a 'malého ceského cloveka' kompromisy byl vytvoren systém masivního vnitřního exilu, dvojího mysleni a apatii.",
        ["EA-1.1.1", "EA-1.3.1", "EA-1.4.2", "EA-1.5.2", "EA-2.2"],
        [("Sovetska invaze", "srpen 1968", "Konec Prazskeho jara"),
         ("Prověrky", "1969-1971", "500K-1M lidi vylučení z KSC, ztráta práce"),
         ("Konsolidace", "1972-1980", "Charta 77, samizdat, paralelní polis"),
         ("Pozdní normalizace", "1980-1988", "Apatii, alkoholismus, vnitřní emigrace"),
         ("Pád", "listopad 1989", "Sametová revoluce")],
        "Reformní komunisté, intelektuálové, umělci, učitelé, věřící, signatári Charty 77, tísíce obyčejných občanů",
        "Detekce probíhala kontinuálně skrze samizdat, exilové vysílání (Hlas Ameriky, RFE), Chartu 77. Po 1989 archívy StB.",
        "Hluboké kulturní jizvy: 'malý cesky clovek', kynismus, nedůvěra v instituce, generační trauma. Post-totalitní kognitivní rezidua dodnes ovlivňují českou společenskou kulturu."
    ),
    (
        "7-romanian-secu-tactics", 7, "Rumunska Securitate taktiky",
        "1948-1989", "Rumunsko",
        "Securitate (Departamentul Securitatii Statului), Ceausescu rezim",
        "Rumunska Securitate kombinovala masivní informátorovou síť (1 IM na 15 občanů) s psychologickou manipulací, fyzickým násilím a institucionální paranoiou. 'Pitesti experiment' (1949-1952) byl jedním z nejbrutálnějších epistemicidálních experimentů — 'reedukace' politických vězňů skrze nucené účast na mučení spoluvězňů.",
        ["EA-1.1.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.2", "EA-2.1", "EA-2.3", "EA-3.1"],
        [("Pitesti experiment", "1949-1952", "Brutální reedukace politických vězňů"),
         ("Konsolidace Securitate", "1952-1965", "Masivní síť informátorů"),
         ("Ceausescuv kult", "1965-1989", "Personální kult, 'Conducator'"),
         ("Systrematizace", "1980-1989", "Bourání vesnic, hlad, izolace"),
         ("Pád", "prosinec 1989", "Revoluce, popravy Ceausescu")],
        "Politicki vězni, intelektuálové, věřící (zvláště uniaté a evangelíci), maďarská a německá mensina, intelektuální elita meziválečná",
        "Plná detekce po revoluci 1989 skrze archivy CNSAS (Consiliul National pentru Studierea Arhivelor Securitatii). Pitesti experiment dodnes nedostatecne zpracovan.",
        "Generační trauma, kultura paranoie, hluboká nedůvěra. Pitesti přeživší vykazují extrémní formy CPTSD a betrayal trauma. Post-komunistická transformace nejtěžší v regionu."
    ),
    (
        "8-iran-revolutionary-courts", 8, "Iránské revoluční soudy",
        "1979-soucasnost", "Íránská islámská republika",
        "Khomeini rezim, Pasdaran, Soudní moc",
        "Íránské revoluční soudy (dadgah-e enqelab) operují mimo standardní právní systém. Kombinují náboženskou autoritu, nucená přiznání (často televizovaná), politickou loajalitu a šari'a interpretaci. Zvláště brutální byly masakry 1988 (5,000-30,000 popraveno za týdny).",
        ["EA-1.1.1", "EA-1.3.1", "EA-1.4.2", "EA-1.6.1", "EA-2.3", "EA-3.1"],
        [("Revoluce", "1979", "Khomeini, vznik islámské republiky"),
         ("První čistky", "1979-1981", "Stoupenci Šáha, sekulární opozice"),
         ("Iran-Iraq War", "1980-1988", "Masakry vězňů 1988"),
         ("Reformní hnutí", "1997-2005", "Khatamiho liberalizace"),
         ("Soucasnost", "2009-", "Zelené hnutí, Mahsa Amini protesty 2022")],
        "Politicki vězni, sekulární aktivisti, ženy odporujicí hijab, Bahá'í, Kurdové, Arabové, LGBTQ+, levicové skupiny (MEK, Tudeh)",
        "Mezinárodní detekce skrze Amnesty International, exilové skupiny, sociální média (zvláště od 2009 a 2022). Vnitřní detekce extremně nebezpečná.",
        "Trvající represe, generační trauma íránské diaspory, ztracené pokolení intelektuálů, dlouhodobé efekty masakru 1988 na rodiny obětí."
    ),
    (
        "9-cuban-akty-repudio", 9, "Kubánské akty represe",
        "1959-soucasnost", "Kuba",
        "Castrovský rezim, CDR (Comités de Defensa de la Revolución)",
        "Kubánské 'actos de repudio' (akty zavržení) jsou organizované davy, které veřejně poníže a pronásledují disidenty, kandidáty na emigraci a 'kontrarevolucionáře'. Kombinace kolektivního násilí, sociální izolace, profesního vyhoštění a ekonomické tísně. Mariel boatlift (1980) a Černé jaro (2003) byly vrchol epizod.",
        ["EA-1.1.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.2", "EA-2.1", "EA-2.3"],
        [("Konsolidace", "1959-1965", "Castrova revoluce, CDR vznik"),
         ("Mariel", "1980", "125,000 emigrantů během 7 měsíců"),
         ("Specialní období", "1990-1998", "Po pádu SSSR, ekonomická krize"),
         ("Černé jaro", "březen 2003", "75 disidentů zatčeno"),
         ("Soucasnost", "2010-", "Hnutí Damas de Blanco, San Isidro")],
        "Disidenti, novinaři, umělci, věřící, LGBTQ+ (UMAP tábory 1965-68), emigrační kandidáti, intelektuálové",
        "Detekce skrze exilové komunity (Miami), mezinárodní organizace, sociální média. Vnitřní detekce vede k aktům represe.",
        "Rozdělené rodiny, traumatizace exilové komunity, generační rezidua, kultura sebecenzury, hluboké rozdělení kubánské spolecnosti."
    ),
    (
        "10-uyghur-reeducation-camps", 10, "Ujgurské 'reedukacní' tábory",
        "2017-soucasnost", "Sin-ťiang, Cina",
        "CCP, Sin-ťiangské Pohranicni jednotky, XPCC",
        "Cinsky 'Vzdelavaci a profesionalni vycvik' system v Sin-ťiangu predstavuje nejvetsi systematicky internačni operacii v 21. století. 1-1.8M Ujguru, Kazachu a dalsich turkicky-mluvicich muslimu prochazi nucenou ideologickou prevychovou: nuceni cinstine, odsuzování islámu, sebekritika, nucená práce, sledovaní DNA a obličeje.",
        ["EA-1.1.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.2", "EA-1.6.1", "EA-2.2", "EA-2.3", "EA-3.1"],
        [("Etablovani", "2014-2016", "Strike Hard kampan, Chen Quanguo prichod"),
         ("Tábory rozsire", "2017-2019", "Masove zatčení, satellite imagery odhalení"),
         ("Globalni odhalení", "2018-2019", "ICIJ, BBC, Human Rights Watch"),
         ("Strategie 'absolventu'", "2019-", "Nucená práce, transfer do tovaren"),
         ("Soucasnost", "2022-", "Kamerové dukazy, lekované dokumenty")],
        "Ujguri, Kazaśi, Hui muslimi, Kyrgyzi, Tadžiki, intelektuálové, věřící, akademičtí pracovníci, podnikatelé",
        "Globalní detekce skrze satellitní snímky (BuzzFeed, ASPI), unikne svedectvi, leakované dokumenty (Xinjiang Papers, Karakax List). Vnitřní detekce nemozna.",
        "Probihajici genocida (US 2021 oficialni klasifikace), ztrata kulturního dedictví, generační trauma diaspory, transgenerační epistemicidalní efekty u děti separovaných od rodičů."
    ),

    # ===== CULT MOVEMENTS (10) =====
    (
        "11-jonestown-collective-suicide", 11, "Jonestown — kolektivní sebevražda",
        "1955-1978", "Indiana, Kalifornie, Guyana",
        "Peoples Temple, Jim Jones",
        "Jim Jones a jeho Peoples Temple skoncily 18. listopadu 1978 v Jonestownu (Guyana) tzv. 'revoluční sebevraždou' — 909 obětí (304 dětí). Klasický případ totální epistemické kapitulace, kde poslední krok 'White Night' tréninků (rituální nácvik smrti) nakonec přešel v realitu.",
        ["EA-1.1.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.1", "EA-1.5.2", "EA-1.6.1", "EA-2.1", "EA-2.3", "EA-3.1"],
        [("Etablování", "1955-1965", "Indianapolis, mezirasová mise"),
         ("Migrace do CA", "1965-1977", "Ukiah, San Francisco, růst vlivu"),
         ("Migrace do Guyany", "1977-1978", "Únik před vyšetřováním Time"),
         ("Eskalace", "1978", "White Night drills, paranoia"),
         ("Tragédie", "18. listopad 1978", "Vražda Ryana, kyanid v Flavor Aid")],
        "Afroameričané, sociálně marginální, ženy, děti, intelektuálové sympatizující s mezirasovou misí",
        "Detekce probíhala dlouhodobě skrze opouštěče (zvláště Concerned Relatives), novináři (San Francisco Examiner). Kongresman Leo Ryan vyšetřoval — byl zavražděn.",
        "Trauma přeživších (33 dospělých uniklo), traumatizace přeživších rodinných příslušníků, vědecká literatura o cult psychology založena, koncepty 'Jonestown koolaid' jako mem."
    ),
    (
        "12-heavens-gate", 12, "Heaven's Gate",
        "1972-1997", "Kalifornie, USA",
        "Marshall Applewhite a Bonnie Nettles",
        "Heaven's Gate (Marshall Applewhite, 'Do', a Bonnie Nettles, 'Ti') skoncily 26. března 1997 hromadnou sebevraždou 39 členů v San Diegu — pohár Hale-Bopp komety. Synkretická směs sci-fi, gnose a křesťanství. Skupina vedla disciplínu androgynní apparenci, kastrace, izolace, intenzivní rituály 'Next Level' přípravy.",
        ["EA-1.1.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.1", "EA-1.6.1", "EA-2.1", "EA-2.3", "EA-3.1"],
        [("Vznik", "1972", "Applewhite a Nettles se setkávají"),
         ("Mise UFO", "1975-1985", "Cestování po USA, recruiting"),
         ("Smrt Nettles", "1985", "Doktrína evolučního přechodu"),
         ("Internet recruiting", "1990-1996", "Webová stránka, video poselství"),
         ("Rancho Santa Fe", "březen 1997", "Sebevražda 39 členů")],
        "Vzdělaní stredostavovští, často s technickým zázemím, vetšinou bez rodinných vazeb v dobe vstupu",
        "Detekce v dobe aktivity byla obtížná kvůli izolaci. Po tragédii forenzní rekonstrukce z webu, deníků, video poselství.",
        "Pojem 'cult suicide' v populární kultuře, výzkum o internetově-medizovaných cult dynamikách (predcházel ISIS online radikalizaci o 20 let)."
    ),
    (
        "13-aum-shinrikyo", 13, "Óm šinrikjó",
        "1984-1995", "Japonsko",
        "Aum Shinrikyo, Šókó Asahara",
        "Šókó Asahara (Cizuo Macumoto) vedl Aum Shinrikyo k sarinovému útoku v tokijském metru (20. března 1995): 13 mrtvých, 5,800 zraněných. Synkretická směs buddhismu, hinduismu, křesťanství a apokalyptiky. Specifický rys: vysoce vzdělaní rekruti (lékaři, vědci) zapojeni do výroby chemických zbraní.",
        ["EA-1.1.1", "EA-1.3.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.1", "EA-1.6.1", "EA-2.1", "EA-2.3", "EA-3.1"],
        [("Etablování", "1984-1989", "Asahara založuje Aum Shinsen no Kai"),
         ("Politická ambice", "1989-1990", "Volby, ztráta, paranoidní obrat"),
         ("Eskalace", "1990-1994", "Vraždy uvnitř, Macumotský sarin útok"),
         ("Tokio metro", "20. březen 1995", "5 lokací sarinového útoku"),
         ("Rozpad", "1995-2018", "Zatčení, soudy, popravy 2018")],
        "Vysokoskolaci, mladi vědci, lékaři, inženýři, hledači spirituality, společenští outsideři",
        "Detekce probíhala částečně skrze rodiny zmizelých členů, novináře (zavraždeni). Plná detekce po útoku 1995. Sledovaní pokračuje pres reorganizovaní Aleph a Hikari no Wa.",
        "Generační trauma japonské spolecnosti, anti-cult legislativa, výzkum o radikalizaci vzdělaných rekrutů (později aplikovan na ISIS, QAnon)."
    ),
    (
        "14-branch-davidians-waco", 14, "Davidiani — Waco",
        "1955-1993", "Waco, Texas, USA",
        "Branch Davidians, David Koresh (Vernon Howell)",
        "David Koresh (Vernon Howell) a Branch Davidians skoncili 19. dubna 1993 ohnem v Mount Carmel (Waco, Texas): 76 mrtvých včetne 25 dětí. Po 51-denním obležení FBI/ATF. Klasický případ apokalyptické sekty s prorokem, polygamií ('House of David'), zbraňovým arzenálem a separací od svetské autority.",
        ["EA-1.1.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.1", "EA-1.6.1", "EA-2.1", "EA-2.3", "EA-3.1"],
        [("Vznik Davidianu", "1955", "Hnutí oddělená od Adventistu sedmého dne"),
         ("Koresh prevzima", "1986-1990", "Vyhnani Roden, etabluje se autorita"),
         ("Eskalace", "1990-1992", "Polygamia, zbraně, prorocky režim"),
         ("ATF nálet", "28. unor 1993", "4 ATF agenti zabiti, 6 davidianů"),
         ("Pad ohnem", "19. duben 1993", "Tank útok, požár, 76 mrtvých")],
        "Adventisticky-pozadi věřící, multikulturní (USA, UK, Australie), rodiny s detmi, hudebníci",
        "Detekce probíhala částečně skrze opouštěče (zvláště Marc Breault). Plné odhalení až po obležení. Kontroverze o postupu FBI/ATF dosud trvá.",
        "Anti-government nálady (Oklahoma City bombing 1995 = 2. výročí Wacoa), debata o federálním overreach, vědecká literatura o cult-government interactions."
    ),
    (
        "15-rajneesh-cult", 15, "Rajneesh / Osho hnutí",
        "1970-1985", "Indie, Oregon (USA)",
        "Bhagwan Shree Rajneesh (Osho), Ma Anand Sheela",
        "Bhagwan Shree Rajneesh (později Osho) vybudoval mezi 1970-1985 nejvetsi cult v moderní západní historii: 200K+ stoupenců. V roce 1981 zaloziel Rajneeshpuram v Oregonu. Pod vedením sekretarky Ma Anand Sheely doslo k bioteroristickemu útoku salmonelou (1984, otravy 751 osob v The Dalles) — největší bioteroristický útok na puda USA do 11. září.",
        ["EA-1.1.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.1", "EA-1.6.1", "EA-2.1", "EA-2.3"],
        [("Indický počátek", "1970-1981", "Pune ašram, neo-tantra"),
         ("Rajneeshpuram", "1981-1985", "63,000 akrů Oregon, město komuny"),
         ("Eskalace Sheely", "1983-1985", "Bioterorismus, plánované vraždy"),
         ("Pád", "září 1985", "Sheela uniká, Bhagwan deportován"),
         ("Návrat", "1986-1990", "Pune jako Osho, smrt 1990")],
        "Z velké části západní vzdělaní střední třída (USA, Evropa), terapeuti, hledači ezoteriky, rozvedení 30-50letí",
        "Detekce skrze opouštěče, novináře (Oregonian), federální vyšetřování (FBI, USDA, CDC). Salmonelu detekoval CDC v roce 1985.",
        "Rozsáhlá literatura, dokumentární seriál Wild Wild Country (2018), vědecká základna pro studium 'corporate cults' a sannyas hnutí."
    ),
    (
        "16-scientology-fair-game", 16, "Scientologie a 'Fair Game' politika",
        "1954-soucasnost", "USA, mezinárodní",
        "Church of Scientology, L. Ron Hubbard, David Miscavige",
        "L. Ron Hubbardova 'Fair Game' policie (1965, formálně 'zrušena' 1968 ale prakticky pokračující) deklaruje, že 'nepřátelé' Scientologie 'může být zbaveni vlastnictví, mohou byt zranění, nasilím obdrženi, podvedeni nebo zničeni'. Operace 'Snow White' (1973-1977) byla největší infiltrace federálních agentur v historii USA.",
        ["EA-1.1.1", "EA-1.3.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.1", "EA-1.5.2", "EA-1.6.1", "EA-2.1", "EA-2.2"],
        [("Vznik Dianetiky", "1950", "Hubbard publikuje 'Dianetics'"),
         ("Etablování", "1954-1967", "Vznik 'Church', Sea Org"),
         ("Snow White", "1973-1977", "Infiltrace IRS, FBI, agentur"),
         ("Miscavige preberi", "1986-", "Po Hubbardově smrti, RPF tábory"),
         ("Soucasnost", "2000-", "Going Clear, Leah Remini, A&E")],
        "Z velké části vzdělaní stredostavovsti (USA), často mladí v dobe vstupu (LRH Sea Org, Cadet Org děti)",
        "Detekce skrze opouštěče, novináře (St. Petersburg Times/Tampa Bay Times), aktivisty (Anonymous 2008), Going Clear knihu/film.",
        "Probíhající právní spory, výzkum o 'corporate cults', svedčení tisíců opouštěčů, dokumentace 'Disconnection Policy' destruující rodiny."
    ),
    (
        "17-children-of-god", 17, "Děti Boha / The Family International",
        "1968-soucasnost", "USA, mezinárodní",
        "Children of God / The Family, David Berg ('Mojžíš David')",
        "David Berg založil Děti Boha v 1968. Charakteristický rys: 'Flirty Fishing' (1974-1987) — sexuální evangelizace ('rybaření na lásku'), kterou ženy členky používaly k získávání nových adeptu a finančním podporovatelu. Sexuální zneužívání dětí dokumentovaný (River Phoenix dospíval ve skupině; Rose McGowan unikla v 10 letech).",
        ["EA-1.1.1", "EA-1.3.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.1", "EA-1.6.1", "EA-2.1", "EA-2.3"],
        [("Vznik", "1968-1972", "Huntington Beach, hippie evangelizace"),
         ("Flirty Fishing", "1974-1987", "Sexuální evangelizace celosvetove"),
         ("Děti Berga", "1980-1995", "Tisíce děti narozené, 'Mo Letters'"),
         ("Reorganizace", "1995-2009", "'The Family International', přejmenování"),
         ("Soucasnost", "2010-", "Druhá generace svedčení (Ricky Rodriguez 2005)")],
        "Mladí hippies, druhá generace narozená do skupiny, mezinárodní (zvláště Latinská Amerika, Asie)",
        "Detekce skrze opouštěče (Deborah Berg), novináře, vyšetřování (UK, Argentina). Druhá generace zveřejnili svedčení po 2000.",
        "Generační trauma druhé generace, sebevraždy a vraždy mezi second generation (Ricky Rodriguez), výzkum o 'born-in' cult experience."
    ),
    (
        "18-nxivm-pyramid", 18, "NXIVM — pyramidový kult",
        "1998-2018", "Albany, NY, USA",
        "NXIVM, Keith Raniere, Allison Mack",
        "Keith Raniere (s Nancy Salzman) vybudoval NXIVM jako 'Executive Success Programs' / personal development pyramid. Tajná podstruktura DOS ('Dominus Obsequious Sororium') obsahovala master-slave hierarchii, sexuální nátlak, obsahování 'collateral' (kompromituujicí materiál) a vypálení Raniereova monogramu na ženskou pánev.",
        ["EA-1.1.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.1", "EA-1.6.1", "EA-2.1", "EA-2.3"],
        [("ESP zacatek", "1998-2003", "Executive Success Programs, MLM model"),
         ("Etablování", "2003-2010", "Albany centrum, vysokoškoláci, celebrity"),
         ("DOS", "2015-2017", "Tajná master-slave struktura"),
         ("Frank Report", "2017", "Frank Parlato whistleblowing"),
         ("Kolaps", "2018-2020", "Zatčení Raniere, Mack, soud, 120 let")],
        "Vzdělaní stredostavovští, ženy 25-45, herečky a influenceřky (Smallville obsazení), Bronfman dědičky",
        "Detekce skrze opouštěče (Sarah Edmondson, Mark Vicente), Frank Parlato bloging, NYTimes, dokumentární série The Vow.",
        "Vědecká literatura o 'sex cults' a coercive control, debata o 'high-control groups' versus 'cults', NXIVM model rozpoznán u dalších MLM/coaching skupin."
    ),
    (
        "19-moonies-recruitment", 19, "'Moonies' — Sjednocení církev",
        "1954-soucasnost", "Korea, USA, mezinárodní",
        "Sjednocení církev (Unification Church), Sun Myung Moon",
        "Sun Myung Moon založil Sjednocení církev v 1954 v Koreji. Charakteristický rys: hromadné svatby ('Blessing'), love bombing recruiting taktiky (zvláště v 70-80. letech v USA), 'heavenly deception' (povolená lež k 'vyšším účelům'), masivní finanční impérium (média, univerzity, zbrojní průmysl).",
        ["EA-1.1.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.1", "EA-1.6.1", "EA-2.1", "EA-2.3"],
        [("Vznik", "1954", "Soul, korejská válka rezidua"),
         ("Expanze do USA", "1970-1985", "Love bombing, vrcholná aktivita"),
         ("Hromadné svatby", "1982-2018", "Madison Square Garden, statisíce párů"),
         ("Po smrti Moona", "2012-", "Hak Ja Han, Sean Moon, Rod of Iron"),
         ("Soucasnost", "2022-", "Souvislost s vraždou Šinzo Abeho")],
        "Mladi univerzitni studenti (USA 70-80. léta), korejští imigranti, multinacionální (zvláště Japonsko, Korea, USA)",
        "Detekce skrze opouštěče, anti-cult hnutí (Steve Hassan zacal jako Moonie opouštěč), vědecký výzkum (Eileen Barker 'The Making of a Moonie' 1984).",
        "Etablovani vědeckého pole 'cult studies', Steve Hassanův BITE model, debata o brainwashing kontroverze. 2022 vražda Abeho znovu otevrela debatu o vlivu sekt v Japonsku."
    ),
    (
        "20-falun-gong-vs-ccp", 20, "Falun Gong vs. KSC",
        "1992-soucasnost", "Cina, mezinárodní",
        "Falun Gong (Li Hongzhi) vs. CCP",
        "Falun Gong (Falun Dafa) byl založen Li Hongzhim v roce 1992 jako qigong-buddhistická praxe. V dubnu 1999 10,000 cvičících protestovalo v Pekingu, což vedlo k 20. červenci 1999 k zákazu CCP. Následující kampaň represe (Office 610) zahrnovala detentní centra, údajné odebírání orgánů, masivní propagandu. Tento případ je komplexní: oboustranné aspekty epistemicidalní operace.",
        ["EA-1.1.1", "EA-1.3.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.2", "EA-1.6.1", "EA-2.1", "EA-2.3", "EA-3.1"],
        [("Vznik", "1992-1996", "Li Hongzhi učí v Cíně"),
         ("Rust", "1996-1999", "Odhady 70-100M cvičících"),
         ("Zhongnanhai protest", "25. duben 1999", "10,000 v Pekingu"),
         ("Zákaz", "20. cervenec 1999", "CCP zákaz, Office 610"),
         ("Diaspora", "2000-", "Epoch Times, Shen Yun, Shen Yun")],
        "Cinsky stredni vek+, intelektuálové, strankoví kadry (před 1999), mezinárodní diaspora",
        "Detekce CCP represe skrze diasporu, Falun Dafa Information Center, mezinárodní organizace. Detekce vnitřních dynamik FLG sporna.",
        "Pretrvavajici represe v Cíně, exilová organizace s vlastní mediální imperium (Epoch Times), kontroverze o ML klamovaní (Shen Yun marketing), debata o oboustranných epistemicidalních dynamikách."
    ),

    # ===== DISINFORMATION OPERATIONS (10) =====
    (
        "21-soviet-active-measures", 21, "Sovětská 'aktivní opatření'",
        "1923-1991", "SSSR, mezinárodní",
        "KGB Dezinformatsiya (Service A), GRU",
        "Sovětská 'aktivnaja měroprijatija' (aktivní opatření) byla systematická operace ve KGB Service A. Klasické operace: 'Operation INFEKTION' (1983-1989, AIDS jako americká biologická zbraň), zfalšované dokumenty (Trust Operation), front organizace (World Peace Council), fingovaná novinařina, kompromitační kampane.",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.3.1", "EA-1.4.2", "EA-1.5.2"],
        [("Trest Operation", "1921-1927", "GPU vytváří falešnou opozici"),
         ("Komintern era", "1919-1943", "Globální propagandaní síť"),
         ("Studená válka", "1947-1985", "World Peace Council, INFEKTION"),
         ("Glasnost", "1985-1991", "Bezmenov svedectvi, demoralizace"),
         ("Postsovět", "1991-", "Pokračování v ruské federaci")],
        "Globální levice, antikoloniální hnutí, intelektuálové, novináři, akademici, neutrální státy",
        "Detekce skrze defektory (Bezmenov, Mitrokhin), americké kontrazpravodajství (Ladislav Bittman, Stanislav Levchenko), Mitrokhinův archiv (1992).",
        "Templát pro pozdější ruské IRA operace, zaklady moderní disinfo studie, dlouhodobá kontaminace levicovych narativu (HIV/AIDS conspiracy theories přetrvávají)."
    ),
    (
        "22-russian-internet-research-agency", 22, "Internet Research Agency (Trolí farma)",
        "2013-soucasnost", "Petrohrad, RU",
        "Internet Research Agency (Olgino), Jevgenij Prigozhin (zemřel 2023)",
        "Internet Research Agency (Olgino trolí farma) v Petrohradě byla zalozena 2013 Jevgenijem Prigozhinem. Operace na sociálních sítích zaměřená na rozdělení západních spolecností: vyrobené identity, koordinované kampane, MAGA + BLM současná amplifikace. Mueller Indictment 2018 dokumentoval operace v US volbach 2016.",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.4.2", "EA-1.5.2"],
        [("Vznik", "2013", "Olgino lokace, Prigozhin financovaní"),
         ("Ukrajina kampan", "2014-", "Krym, Donbas IO"),
         ("US volby 2016", "2014-2017", "Translator Project, FB/IG/TW"),
         ("Mueller indictment", "16. unor 2018", "13 IRA pracovníků obviněno"),
         ("Soucasnost", "2022-", "Ukrajinská válka, Wagner, smrt Prigozhin")],
        "Polarizovane americké demografie (jak konzervativci, tak progresivisté), evropští populisté, ukrajinští stoupenci",
        "Detekce skrze americké zpravodajství (Mueller), tech firmy (Twitter, Facebook removals), forenzní analytik (Renee DiResta, New Knowledge), jurnalisticke vyšetřování (RBC, Meduza).",
        "Templát pro další státem-sponzorované IO, výzkum o 'computational propaganda', debate o platformové odpovědnosti, dlouhodobé efekty na demokratickou důvěru."
    ),
    (
        "23-cambridge-analytica", 23, "Cambridge Analytica",
        "2013-2018", "UK, USA",
        "Cambridge Analytica, SCL Group, Alexander Nix, Christopher Wylie",
        "Cambridge Analytica (CA, dceřinná SCL Group) získala 87M Facebook profilů skrze Aleksandr Koganův 'thisisyourdigitallife' app. CA tvrdila, že použila data k mikrocíleni voličů v Brexitu (2016) a Trumpově kampani (2016). Christopher Wylie whistleblowing (březen 2018) odhalil rozsah operací.",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.4.2", "EA-1.5.2"],
        [("SCL Group zacatek", "1990-2013", "Defense IO contracts"),
         ("Cambridge Analytica", "2013-2018", "Trump, Brexit, Kenya, Nigeria"),
         ("Koganova app", "2014", "Facebook data harvesting"),
         ("Wylie whistleblowing", "březen 2018", "The Guardian, Channel 4"),
         ("Kolaps", "květen 2018", "CA bankrot, FB pokuta $5B")],
        "Voliči západních demokracií (US, UK), africké volby (Keňa 2013, Nigérie 2015), Trinidad a Tobago",
        "Detekce skrze Christopher Wylie + Brittany Kaiser whistleblowing, novinaři (Carole Cadwalladr, Channel 4 Cathy Newman), Information Commissioner's Office (UK).",
        "GDPR enforcement první test, dokumentární The Great Hack (2019), výzkum o 'psychographic targeting' (s otázkami o reální efektivitě), trvající debata o platformových odpovědnostech."
    ),
    (
        "24-anti-vaxx-aids-disinfo", 24, "Anti-vaxx & AIDS dezinformace",
        "1980-soucasnost", "globalní",
        "Multiple aktéři: KGB, alternativní zdravotní průmysl, sociální média",
        "Vakcinacní hesitance a AIDS-denial dezinformační operace mají mnoho zdrojů, ale dele dokumentovaná je sovětská 'Operation INFEKTION' (1983), která tvrdila, že HIV byl vyvinut v US biolab Fort Detrick. AIDS-denial v Jihoafrické republice (Mbeki, Tshabalala-Msimang) způsobila odhadem 330,000 zbytecnych umrti.",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.4.2", "EA-1.5.2"],
        [("INFEKTION zacatek", "1983", "KGB Bulharsky deník 'Patriot'"),
         ("Globalizace", "1985-1991", "Globalní recyklace narativu"),
         ("AIDS denialism", "1999-2008", "Mbekiho jihoafrická politika"),
         ("Anti-vaxx vlna", "1998-soucasnost", "Wakefield 1998, sociální média"),
         ("COVID era", "2020-", "Vakcinacní hesitance, mRNA narativy")],
        "Globalní populace, zvláště LGBT komunity (HIV stigma), afričané (HIV epidemie), současně rodiče (vakcinacní hesitance)",
        "Detekce HIV-fakta skrze biomedicínský konsensus, INFEKTION dokumentace skrze CIA, post-Sovetský vyzkum, GRADE evidence pyramidy.",
        "Dlouhotrvající nedůvěra ve verejné zdraví, pretrvavajici HIV stigma, COVID era reaktivace anti-vaxx narativu, debata o roli sociálních médií v 'infodemie'."
    ),
    (
        "25-tobacco-doubt-strategy", 25, "Tabákový průmysl — 'Doubt Strategy'",
        "1953-1998", "USA, mezinárodní",
        "Tobacco Industry Research Committee (TIRC), Hill+Knowlton",
        "Tabákový průmysl reagoval na rakovinu/kouření důkazy (1950+) sofistikovanou kampaní 'manufacturing doubt'. Klíčový dokument: Brown & Williamson Smoking and Health Proposal (1969): 'Doubt is our product...' Vyvíjeli pseudoškola, plateni vědci, attac on epidemiologie. Tato strategie se stala templátem pro klimaticky deniál a další.",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.3.1", "EA-1.4.2"],
        [("Doll & Bradford Hill", "1950-1954", "Britská lékařská asociace, kausalita"),
         ("TIRC zalozen", "1954", "PR firma Hill+Knowlton"),
         ("Pseudoškola", "1960-1990", "Council for Tobacco Research"),
         ("Master Settlement", "1998", "$206B, dokumenty zveřejněny"),
         ("Globální transmisie", "1990-", "Templat pro climate denial, opioidy")],
        "Globální kuřáci, zvláště mladí (cílení marketing), 'svobodný výběr' framing, méně vzdělaní (sociální gradient)",
        "Detekce skrze biomedicínský konsensus (Doll, Hill, Hammond, Auerbach), whistleblowing (Jeffrey Wigand 1996), Master Settlement Agreement dokumenty (1998).",
        "Templát pro 'tobacco strategy' v jiných odvětvích (Naomi Oreskes, 'Merchants of Doubt' 2010), trvající globální zdravotní zátěž (8M úmrtí/ročně), Master Settlement struktura."
    ),
    (
        "26-climate-denial-think-tanks", 26, "Klimaticky deniál — think tanky",
        "1989-soucasnost", "USA, mezinárodní",
        "Heartland Institute, CEI, Cato, Exxon, Koch network",
        "Klimaticky deniál byl systematicky financován fosilním průmyslem (Exxon, Koch industries) skrze think tanky (Heartland Institute, Competitive Enterprise Institute, Cato). Strategicky prevzal 'tobacco doubt' templát: zfalšování konsensu, zvýrazňování nejistot, attacks on klimaticky vědce, 'Climategate' email leak (2009). 'Merchants of Doubt' (Oreskes, Conway 2010) dokumentuje stejné aktéry napříč odvětvími.",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.3.1", "EA-1.4.2"],
        [("Globalní rocni klimaticky výzkum", "1979", "Charney report"),
         ("API memorandum", "1998", "API Communication plan, $5M ročně"),
         ("'Climategate'", "2009", "CRU email leak, distorzia"),
         ("Exxon vědelo", "2015", "InsideClimate News, LA Times investigation"),
         ("Soucasnost", "2020-", "'Merchants of Doubt' templát rozpoznan")],
        "Americka voličská základna, mezinárodní fosilní průmyslové státy, 'starší vzdělaní muži' demografika nadprůměrne",
        "Detekce skrze klimaticky vědecký konsensus (IPCC), investigative journalism (InsideClimate News, LA Times), Exxon's own internal documents (CO2 sensitivity studie 1980).",
        "Stáletrvajici opožděné akce, generační konflikt, právní spory (Exxon vs. NY, Massachusetts), trvající dezinformacní operace v sociálních médiích a politické komunikaci."
    ),
    (
        "27-vaccine-hesitancy-amplification", 27, "Amplifikace vakcinační hesitance",
        "1998-soucasnost", "globalní",
        "Andrew Wakefield, anti-vaxx influencéři, sociální média algoritmy",
        "Andrew Wakefieldův Lancet paper (1998) tvrdil souvislost MMR vakciny a autismu — fraudulentně podle GMC investigace (2010). Paper byl retraktován (2010), Wakefield dizabilitován. Ale dezinformační účinek pokračuje skrze sociální média algoritmy (FB, YT, IG), influencer ekonomiku, Robert F. Kennedy Jr., spaní politikou (CDC, FDA distrust).",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.4.2", "EA-1.5.2"],
        [("Wakefield Lancet paper", "1998", "MMR-autismus tvrzení"),
         ("Brian Deer investigation", "2004-2010", "Sunday Times odhalení podvodu"),
         ("Lancet retraction", "2. unor 2010", "GMC dizabilitace"),
         ("Sociálně-mediální vlna", "2015-2020", "FB, YT amplifikace"),
         ("COVID era", "2020-", "Vakcinacní hesitance proti mRNA")],
        "Rodiče malych deti, zvláště s vyšším vzděláním (vyzkum naznačuje), sociálně-medialni komunity, alternativní zdravotní spotrebitele",
        "Detekce skrze epidemiologický konsensus (replikace neuspeli najit MMR-autismus link), Brian Deer's investigative journalism, GMC oficialní disabilitace.",
        "Epidemie spalniček znovu (Disney 2014, Samoa 2019, Europe 2018-2019), dlouhodoba zaver dovery v zdravotni system, COVID era amplifikace, debate o roli sociálních platforem."
    ),
    (
        "28-qanon-rabbit-hole", 28, "QAnon — 'rabbit hole'",
        "2017-soucasnost", "USA, mezinárodní",
        "Anonymní 'Q' (Ron a Jim Watkins, FBI vyšetřování), 8chan/8kun infrastruktura",
        "QAnon začal jako anonymní '4chan' prispevky (říjen 2017) údajne od insidera 'Q'. Centrální narrativ: globalní pedofilní síť (Hollywood, demokrati), kterou Trump tajně rozbíjí ('the storm'). FBI klasifikuje QAnon jako domestic terror threat (2019). Lidé umírali (Pizzagate, Edgar Welch), zúčastnili se útoku na Kapitol (6. leden 2021).",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.4.2", "EA-1.5.1", "EA-1.5.2"],
        [("Q začíná postovat", "říjen 2017", "4chan, později 8chan, 8kun"),
         ("'The Plan'", "2018-2020", "'Where We Go One We Go All' (WWG1WGA)"),
         ("Sociální mainstream", "2019-2020", "FB skupiny, IG influencéři"),
         ("Kapitol útok", "6. leden 2021", "QAnon Shaman, multiple participants"),
         ("Reorganizace", "2021-", "Ron Watkins kongresová kandidatura, post-Trump")],
        "Polarizovani konzervativci, sociálne izolovani jedinci, 'wellness mom' demografika, evangeličtí kresťané, globální rezonance (Německo, UK, Brazílie, Japonsko)",
        "Detekce skrze NBC News (Brandy Zadrozny), tech firma deplatforming (Twitter, FB 2020-2021), FBI threat assessments, výzkum (Travis View, QAA podcast).",
        "Trvající dezinformacní ekosystém, 6. leden trauma, výzkum o 'lonely funny syndrome' a online radikalizace, globalní transmise (NSDAP-podobne dynamiky v Německu)."
    ),
    (
        "29-pizzagate-cascade", 29, "Pizzagate — kaskáda",
        "2016", "USA",
        "4chan, Reddit, sociální média influenceři",
        "Pizzagate (říjen-prosinec 2016) byl rapidní konspirační kaskáda spuštěna leakem Podestovych emailů (WikiLeaks). Aktéři interpretovali 'cheese pizza' jako kódové slovo pro pedofilie, lokalizovali to do Comet Ping Pong pizzerie ve Washingtonu DC. 4. prosince 2016 Edgar Welch vstoupil do restaurace s AR-15 'aby vyšetřil'. Předzvěst QAnon.",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.4.2", "EA-1.5.1"],
        [("Podesta emails", "říjen 2016", "WikiLeaks"),
         ("4chan vznik teorie", "30. říjen 2016", "Anonymní pribehu o 'cheese pizza'"),
         ("Reddit šíření", "listopad 2016", "/r/pizzagate subreddit"),
         ("Welchova akce", "4. prosinec 2016", "AR-15 v Comet Ping Pong"),
         ("QAnon vznik", "říjen 2017", "Pizzagate jako 'Q' template")],
        "4chan/Reddit ekosystém, alt-right Twitter, posun do mainstreamu skrze Mike Cernovich, Alex Jones (Infowars)",
        "Detekce real-time skrze fact-checking (Snopes, NYT), DC police, akademický výzkum o cascading conspiracies. Reddit zakázal /r/pizzagate (listopad 2016).",
        "Templát pro QAnon, výzkum o 'rapid conspiracy formation' v sociálních médiích, demonstrace fyzických rizik online dezinformací (Welch by mohl zabít)."
    ),
    (
        "30-deep-state-narrative", 30, "Naratrativ 'deep state'",
        "2016-soucasnost", "USA, mezinárodní",
        "Steve Bannon, Trump kruh, alt-right ekosystém",
        "'Deep state' narativ (původně z tureckého kontextu - 'derin devlet') byl převzat americkou pravicí během Trumpova prezidentství. Tvrzení: tajná síť úředníků, zpravodajských agentur a 'establišmentu' systematicky podkopává Trumpa. Tento narativ se stal organizujícím principem řady konspiračních teorií (QAnon, election fraud, COVID).",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.4.2", "EA-1.5.2"],
        [("Turecký původ", "1996+", "Susurluk skandál, derin devlet"),
         ("Americka adopce", "2016-2017", "Bannon, Mike Lofgren"),
         ("Trump prezidentství", "2017-2021", "Mueller vyšetřování jako 'deep state'"),
         ("Volby 2020", "2020-2021", "Election fraud claims"),
         ("Soucasnost", "2024-", "RFK Jr., Tucker Carlson, MAGA")],
        "MAGA základna, alt-right, libertarianci, evangelickí konzervativci, spojené přes Twitter, Truth Social, Telegram",
        "Detekce skrze investigativní žurnalistiku (Mueller report 2019), Senate Intelligence Committee reports, soudní rozhodnutí (60+ neúspěšných volebních spor)",
        "Trvající kontaminace politické debaty, generační rozkol, neuvěřitelná situace 6. ledna, dlouhodobé efekty na institucionální důveru."
    ),

    # ===== ACADEMIC/SCIENTIFIC CASES (10) =====
    (
        "31-lysenko-soviet-genetics", 31, "Lysenko — sovětská 'genetika'",
        "1928-1965", "SSSR",
        "Trofim Lysenko, Stalinův režim",
        "Trofim Lysenko (s podporou Stalinua, později Chruščova) etabloval pseudovědeckou 'sovětskou genetiku' založenou na dědičnosti získaných vlastností (lamarkismus). Klasická genetika (Mendel, Morgan) byla prohlášena za 'buržoazní'. Vyživovací důsledky: hladomory, kolaps zemědělství. Vědecký důsledek: zničení sovětské genetiky na 30+ let. Nikolai Vavilov (světová špička) zahynul v gulagu (1943).",
        ["EA-1.1.1", "EA-1.3.1", "EA-1.4.2", "EA-1.5.2", "EA-1.6.1", "EA-2.1"],
        [("Lysenko vznik", "1928-1935", "Mladý agronom, propaganda 'jarovizace'"),
         ("Konsolidace", "1935-1948", "Politicka podpora Stalinua"),
         ("VASKhNIL", "srpen 1948", "Konference, oficialní zákaz genetiky"),
         ("Vavilovova smrt", "26. leden 1943", "Saratov, hladomor"),
         ("Pad", "1962-1965", "Po Chruščovově pádu")],
        "Sovětská vědecká komunita, biologové, agronomové, ucitelé biologie. Globální dopad: zemědělská spolupráce s Cínou (přispelo k Velkému skoku 1958-1962).",
        "Detekce uvnitr SSSR nemozna pred 1965. Vneji vedecky konsensus mel jasno od 1930s (West genetiky), ale sovětští vědci byli izolovani.",
        "Templát 'Lysenkoismu' jako konceptu pro politicky-řízenou pseudovědu, dlouhodobé vědecké zaostávání, výzkum o vědecké svobodě a politickém vlivu na vědu."
    ),
    (
        "32-tuskegee-syphilis-study", 32, "Tuskegee syfilitická studie",
        "1932-1972", "Tuskegee, Alabama, USA",
        "U.S. Public Health Service, CDC",
        "Tuskegee 'Study of Untreated Syphilis in the Negro Male' (USPHS, později CDC) sledovala 399 afroamerických mužů s syfilis a 201 kontrol bez jejich informovaného souhlasu po 40 let (1932-1972). Studie pokracovala i poté, co se penicilin stal standartní léčbou (1947). 28 mužů zemřelo přímo na syfilis, 100+ na komplikace; 40 manželek nakaženo, 19 dětí narozenych s kongenitalní syfilis.",
        ["EA-1.1.1", "EA-1.4.2", "EA-1.5.2", "EA-1.6.1", "EA-2.1"],
        [("Vznik studie", "1932", "Macon County, Tuskegee Institute"),
         ("Penicillin éra", "1947", "Léčba zdraží, ale subjekti neléceni"),
         ("Pokracovani", "1947-1972", "40 let bez intervence"),
         ("Heller whistleblowing", "26. červenec 1972", "Peter Buxtun, Jean Heller AP"),
         ("Konec", "listopad 1972", "Studie zastavena, Belmont Report 1979)")],
        "399 afroamerických mužů s pozdní syfilis, jejich rodiny (manželky nakazene), Macon County komunita, širší afroamerická populace (důvěra v zdravotnictví)",
        "Detekce skrze Peter Buxtun whistleblowing (1972), Jean Heller's AP article. Předtím interní whistleblowing ignorován po desetiletí.",
        "Trvající nedůvěra v zdravotnictví v afroamerické komunite (HIV epidemie, COVID vakcinace), Belmont Report 1979 a federální regulace lidských subjektu, Clinton omluva 1997."
    ),
    (
        "33-replication-crisis-psychology", 33, "Replikační krize v psychologii",
        "2011-soucasnost", "globalní akademie",
        "Široká akademická komunita; klíčové: Brian Nosek, Daniel Kahneman",
        "Replikační krize v psychologii (počátek cca 2011 s Daryl Bem 'Feeling the Future' paper o psi efekty publikovaným v JPSP) odhalila, že velká část slavných paperů nereplikuje. Reproducibility Project (Nosek 2015): jen 36% z 100 testovaných paperů úspěšně replikovalo. Power posing (Carney, Cuddy, Yap 2010), ego depletion (Baumeister), priming effects — všechno pod otázkou.",
        ["EA-1.2.1", "EA-1.3.1", "EA-1.4.2"],
        [("Bem psi paper", "2011", "JPSP, anomalní statistiky"),
         ("Many Labs 1", "2014", "Klein et al., 13/16 replikoval"),
         ("Reproducibility Project", "2015", "Nosek, 36% replikace"),
         ("Power posing pad", "2016", "Carney 'I do not think...'"),
         ("Soucasnost", "2020-", "Preregistrace, Open Science")],
        "Akademičtí psychologové, zvláště social/cognitive psychology, doktorandi (kariérní krize), ale i policy makers (sciencepop sciencepop, TED talks)",
        "Detekce skrze open data movement (Center for Open Science, Brian Nosek), preregistrované replikace, p-curve analysis (Simonsohn).",
        "Strukturální reformy: preregistrace, open data, registered reports, větší pozornost statistické moc. Nedořešeno: kariérní incentivy stále favorize novelty over replication."
    ),
    (
        "34-stapel-fraud-case", 34, "Diederik Stapel — fabrikace dat",
        "1990-2011", "Nizozemsko",
        "Diederik Stapel, Tilburg University",
        "Diederik Stapel byl uznávaný sociální psycholog (Tilburg University, držitel Career Trajectory Award 2009 ASPSP). V září 2011 odhalili tří doktorandi (Whistleblowers), že Stapel fabrikoval data pro 50+ paperů přes 16+ let (1990-2011). Levelt Committee report (2011-2012) zdokumentovalo systematicky podvod. 58 paperů retraktovaných (jeden z největších v historii vědy).",
        ["EA-1.1.1", "EA-1.4.2", "EA-1.5.2", "EA-1.6.1"],
        [("Začátek kariéry", "1990-1995", "Disertace Amsterdam"),
         ("Růst slávy", "1995-2010", "Groningen, Tilburg, top journals"),
         ("Fabrikace stoupa", "2008-2011", "Postupně víc smyšlených dat"),
         ("Whistleblowing", "27. srpen 2011", "3 doktorandi"),
         ("Pad", "září 2011", "Suspenze, dobrovolné přiznání")],
        "Akademická komunita sociální psychologie, doktorandi spoluautoři (kariéry zničené), pole mass priming/embodied cognition (substantialní část literatury)",
        "Detekce skrze interní whistleblowing (3 odvážní doktorandi), Levelt Committee forenzní statistická analýza dat.",
        "Templát pro fraud detection v dalších případech (Sanna, Förster, Hauser), reformy v PhD supervize, Stapelova autobiografie 'Faking Science' (2014) jako case study."
    ),
    (
        "35-schon-superconductor-fraud", 35, "Jan Hendrik Schön — supravodivost podvod",
        "1998-2002", "Bell Labs, Princeton, NJ, USA",
        "Jan Hendrik Schön, Bell Labs",
        "Jan Hendrik Schön v Bell Labs publikoval cca 90 paperů od 1998-2002, z toho 17 v Nature/Science. Tvrdil průlomové výsledky v supravodivosti, jednomolekulárních tranzistorech, plastických laserech. V květnu 2002 fyzici (Lydia Sohn, Paul McEuen) zjistili duplicitní grafy v různých paperech. Beasley Committee (2002): podvod v 16 z 25 zkoumaných paperů. 9 Nature, 7 Science papers retraktováno.",
        ["EA-1.1.1", "EA-1.4.2", "EA-1.5.2", "EA-1.6.1"],
        [("Schön přichází Bell Labs", "1998", "Po PhD Konstanz"),
         ("Růst", "1998-2001", "1 paper za 8 dni v jednom období"),
         ("Sohn-McEuen detekce", "duben 2002", "Duplicitní grafy"),
         ("Beasley Committee", "květen-září 2002", "Investigation"),
         ("Vyrazení", "září 2002", "Bell Labs propustil")],
        "Akademická komunita kondenzované fyziky, mladí fyzici inspirovaní 'průlomy', ti, kdo se pokoušeli replikovat (ztracený čas)",
        "Detekce skrze peer review (Sohn, McEuen, ostatní), Beasley Committee forenzní analýza grafů (FFT analýza šumu odhalila kopirovaná data).",
        "Templát pro 'graph forensics', diskuse o tlaku na publikaci v top journals, otázky o peer review failures (papers slipped past reviewers po 4 roky)."
    ),
    (
        "36-cold-fusion-controversy", 36, "Studená fúze — kontroverze",
        "1989-soucasnost", "Utah, USA, mezinárodní",
        "Martin Fleischmann, Stanley Pons, University of Utah",
        "23. března 1989 Pons a Fleischmann (University of Utah) na press konferenci tvrdili, že dosáhli 'studené fúze' (jaderná fúze při pokojové teplote v palladiu/deuterium ćelu). Jejich tvrzení obešlo peer review (předem ohlaseno na konferenci). Replikační pokusy globalne selhaly. Patentová Office (USPTO) odmítla patenty. Cold fusion je dnes synonymum 'pseudoscience' nebo 'pathological science'.",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.3.1", "EA-1.4.2", "EA-1.5.2"],
        [("Press konference", "23. březen 1989", "Salt Lake City"),
         ("Replikační pokusy", "duben-květen 1989", "MIT, Caltech, ostatní"),
         ("DOE Panel report", "listopad 1989", "Skeptický nález"),
         ("Univ. Utah skepse", "1990-1991", "Pons opouští US"),
         ("Soucasnost", "1990-", "LENR komunita, Andrea Rossi 'E-Cat')")],
        "Globalní fyzikální komunita (ztracený čas), univerzity (financování ztracene), media spotrebitele (false hope o čistých zdrojích), pozdější LENR/E-Cat oběti.",
        "Detekce rapidne skrze replikační selhání (MIT calorimetry analysis), DOE panel report (1989), peer review.",
        "Templát pro 'pathological science' (Langmuir 1953 koncept), výzkum o 'when science fails right' (peer review zafungoval), pretrvavajici LENR komunita s dalšími podvody."
    ),
    (
        "37-recovered-memory-controversy", 37, "Recovered memory — kontroverze",
        "1980-2000", "USA, mezinárodní",
        "Bessel van der Kolk, John Bradshaw, popularní 'inner child' terapeuti",
        "Recovered memory therapy (RMT) byla rozšířena 1980-90. let mezi terapeuty (zvláště pro 'incest survivors'). Klienti (často ženy 30-50) byli vedeni k 'vzpomínání' na potlačované traumy z dětství skrze hypnózu, vodítka, 'inner child' práce. Výzkum (Loftus, Schacter, McNally) demonstroval, že tyto 'vzpomínky' lze snadno fabrikovat sugescí. Vyústilo v destrukce mnoha rodin a 'satanic panic' hysterii (1980).",
        ["EA-1.1.1", "EA-1.4.2", "EA-1.5.1", "EA-1.6.1"],
        [("'Sybil' kniha", "1973", "Etabluje multiple personality"),
         ("Bass-Davis 'Courage to Heal'", "1988", "Vlivná self-help kniha"),
         ("Vrchol RMT", "1985-1995", "Tísíce 'recovered memory' žalob"),
         ("Loftus výzkum", "1990-2000", "False memory implantace prokázána"),
         ("Pad", "1995-2000", "Soudní spory proti terapeutům")],
        "Z velké části ženy stredostavovs 30-50, klienti psychoterapie, jejich rodiny (otcové obviněni z incestu fabrikovaně), děti v daycare 'satanic panic' (McMartin)",
        "Detekce skrze experimentalní psychologii (Elizabeth Loftus 'lost in the mall' studie), False Memory Syndrome Foundation (1992), retractions (Sybil koncept revidován).",
        "Trvající debata o trauma vs. false memory, varovne signály pro therapy fads, vědecké potvrzení dissociated amnesia v reálných případech vs. iatrogenní 'recovered' vzpomínky."
    ),
    (
        "38-satanic-panic-1980s", 38, "'Satanická panika' 80. let",
        "1980-1995", "USA, UK, mezinárodní",
        "Multiple aktéři: terapeuti, prosekutoři, evangelikálové, daytime TV",
        "'Satanic Ritual Abuse' (SRA) panika kombinovala recovered memory therapy, evangelikální démonologii a moral panic. Klíčové případy: McMartin Preschool (1983-1990, nejdražší soud v US historii, no convictions), Kern County (Bakersfield), Wenatchee (1994-1995). Tisíce nevinných obětí (ucitele, rodiče, děti) traumatizovany. 'Satanic Panic' byl globální (UK Rochdale, Orkney, ASLAN podobné případy).",
        ["EA-1.1.1", "EA-1.4.1", "EA-1.4.2", "EA-1.5.1", "EA-1.5.2"],
        [("Michelle Remembers", "1980", "Pazder, Smith, falesny memoir"),
         ("McMartin start", "1983", "Judy Johnson allegations"),
         ("Vrchol", "1985-1990", "Tísíce SRA případů, talkshow"),
         ("Skepse rost", "1990-1995", "FBI Lanning report 1992"),
         ("Pad", "1995-2000", "Většina convictions overturned)")],
        "Daycare učitele, rodiče v rozvodových případech, evangelickí pastoři, děti vyslýchané sugestivně, jejich rodiny",
        "Detekce skrze FBI Special Agent Kenneth Lanning report 1992, kontradikce v 'recovered memories', PBS Frontline reporting (Innocence Lost), právní reformy.",
        "Trvající wrongful convictions (někteří v vězení dodnes), templát pro QAnon (#Pizzagate, 'cabal' rhetoric), výzkum o moral panics, dlouhodobé efekty na komunity."
    ),
    (
        "39-discredited-vaccine-autism", 39, "Diskreditovaná vakcína-autismus 'studie'",
        "1998-soucasnost", "UK, mezinárodní",
        "Andrew Wakefield, The Lancet (publikace), Brian Deer (whistleblowing)",
        "Andrew Wakefield publikoval 28. února 1998 v The Lancet paper o 12 dětech, tvrdící souvislost MMR vakcíny, autismu a entrokolitidy. Brian Deer's investigative journalism (Sunday Times, 2004-2010) odhalil: (1) finanční konflikt zajmu (£435K od právníků žalujících výrobce vakcíny), (2) fabrikace dat (5/12 dětí mělo problémy před vakcínou), (3) etické porušení. Lancet retraktoval 2. února 2010, GMC zbavil Wakefielda licence.",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.3.1", "EA-1.4.2", "EA-1.5.1"],
        [("Wakefield Lancet paper", "28. unor 1998", "12 deti, MMR-autismus tvrzení"),
         ("Brian Deer investigation", "2004", "Sunday Times zacatek"),
         ("Replikace selhávají", "1999-2010", "Madsen 2002, Jain 2015 — žádný link"),
         ("Lancet retraction", "2. unor 2010", "Plně retraktován"),
         ("GMC dizabilitace", "24. květen 2010", "Wakefield zbaven licence")],
        "Globální rodiče malych deti, zvláště v UK, USA. Sekundární obeti: deti s vakcinacni hesitanci rodiči (zranitelnost vůči spalničkam, rubella, mumps).",
        "Detekce skrze Brian Deer (BMJ pak Sunday Times), epidemiologickou replikaci (Madsen 2002 v NEJM), oficiální GMC investigation (217 dní hearings).",
        "Trvající anti-vaxx hnutí (Wakefield jako celebrity v US), epidemie spalniček (Disney 2014, Samoa 2019), templát pro pozdější dezinformační operace, dlouhodobá ztráta důvěry."
    ),
    (
        "40-fda-opioid-approval", 40, "FDA schválení OxyContin / opioidní krize",
        "1995-soucasnost", "USA",
        "Purdue Pharma, Sackler family, FDA",
        "FDA schválila Purdue Pharmaův OxyContin (oxykodon, prolonged-release) v prosinci 1995. Oznacení: 'iatrogen závislost je velmi vzácná u pacientů s legitimní bolestí' — toto tvrzení nebylo podloženo důkazy. Purdue invest. >$200M na marketing s 'pseudoscience' (5% addiction rate myth, fabrikované neuroscience). Výsledek: 500K+ úmrtí na opioidní předávkování v USA 1999-2020. Sackler family zaplatila $4.5B settlement (2021).",
        ["EA-1.1.1", "EA-1.2.1", "EA-1.3.1", "EA-1.4.2", "EA-1.5.2", "EA-1.6.1"],
        [("FDA approval", "prosinec 1995", "OxyContin schválena"),
         ("Marketing kampan", "1996-2010", "Purdue $200M+, plateni KOL"),
         ("První úmrtí vlna", "1999-2010", "Prescription opioid epidemic"),
         ("Heroin/fentanyl posun", "2010-soucasnost", "Heroin (2010), fentanyl (2013)"),
         ("Sackler settlement", "2021-2023", "$6B+, ale rodina ne v vezeni)")],
        "Pacienti s chronicalní bolestí, lékaři ovlivnení 'opioid friendly' guidelines, Apalačské/rurální americke regiony (PA, WV, OH, KY)",
        "Detekce skrze epidemiology (CDC), investigative journalism (Patrick Radden Keefe 'Empire of Pain' 2021, Beth Macy 'Dopesick' 2018), právní spory (Massachusetts AG, Maura Healey).",
        "500K+ úmrti, generační trauma v afektovanych regionech, masivní právní settlements (Sackler, McKinsey), reformy regulace opioidů, ale problém pokračuje (fentanyl)."
    ),
]

assert len(CASES) == 40, f"Expected 40 cases, got {len(CASES)}"

INDEX_CONTENT = """+++
title = "Historicke pripady — systematicka epistemicka destrukce"
description = "40 zdokumentovanych historickych pripadu systematicke epistemicke destrukce: totalitni rezimy, kulty, dezinformace, akademicke a vedecke selhání. Defenzivni analyza, ne glorifikace."
weight = 75
sort_by = "weight"
template = "section.html"

[taxonomies]
tags = ["kompendium", "historicke-pripady", "ea", "defenzivni-analyza"]
categories = ["historie", "klinicke", "akademicke"]

[extra]
section_icon = "📚"
toc = true
parent = "kompendium"
+++

# Historicke pripady — 40 zdokumentovanych instanci

40 historicky zdokumentovanych pripadu systematicke epistemicke destrukce (epistemic annihilation, EA), strukturovanych analytic skrze EA framework. Vsechny pripady jsou plne verejne dokumentovane v historicke literature.

> WARNING: Tato sekce slouzi vyhradne pro **defenzivni analyzu** — pro lepsi detekci, prevenci a klinickou pripravu. **Zadna glorifikace metod, technik ani aktoru.** Vsechny EA techniky jsou popsany v defenzivnim kontextu.

## Tematicke kategorie

### Totalitni rezimy (10)
Stalinismus, maoismus, khmersky genocidalni rezim, severokorejsky Juche, Stasi Zersetzung, ceskoslovenska normalizace, rumunska Securitate, iranska revolucni justice, kubanske akty represe, ujgursky internacni system.

### Kultovni hnuti (10)
Jonestown kolektivni sebevrazda, Heaven's Gate, Aum Shinrikyo, davidiani Waco, Rajneesh, scientologie Fair Game, Children of God, NXIVM pyramidova struktura, Sjednocena cirkev (Moonies), Falun Gong vs. CCP dynamika.

### Dezinformacni operace (10)
Sovetska aktivni opatreni, Internet Research Agency, Cambridge Analytica, anti-vakcinacni a AIDS-denial dezinformace, tobacco doubt strategy, klimaticky denial think-tanky, vakcinacni hesitance amplifikace, QAnon, Pizzagate, deep state narativ.

### Akademicke a vedecke selhání (10)
Lysenko sovetska 'genetika', Tuskegee syfiliticka studie, replikacni krize v psychologii, Stapel fabrikace dat, Schon supravodivost podvod, cold fusion kontroverze, recovered memory therapy, satanic panic 80. let, diskreditovana Wakefieldova MMR-autismus 'studie', FDA opioid scheme.

## Metodicky pristup

Kazdy pripad je analyzovan v 10 sekcich:
1. Historicky kontext
2. Mechanismy EA aplikovane
3. Casova osa
4. Postizena populace
5. Detekce a reakce
6. Dlouhodobe nasledky
7. EA techniky mapovani (specific kody)
8. Klinicke pouceni
9. Cross-linky
10. Footer

## Klinicke pouziti

Tyto pripady slouzi jako:
- **Vzdelavaci material** pro klinicky tym
- **Detekcni reference** pro identifikaci aktualnich vzorcu
- **Forenzni reference** pro post-hoc analyzu pripadu
- **Vyzkumna baze** pro akademicke studie

## Cross-linky

- [Sekce 03: Zakladni kategorie EA](/kompendium/03-zakladni-kategorie/)
- [Sekce 04: Terminalni protokoly](/kompendium/04-terminalni-protokoly/)
- [Case Studies — anonymizovane klinicke](/kompendium/case-studies/)
- [Glossary](/glossary/)
- [Detection Signatures](/kompendium/detection-signatures/)
"""

(OUTPUT_DIR / "_index.md").write_text(INDEX_CONTENT)


def slugify_section(s):
    return s.lower().replace(" ", "-").replace(".", "").replace(",", "")


def render_article(case):
    (slug, weight, title, period, region, regime, thesis, ea_codes, phases, populations, detection, longterm) = case

    ea_links = "\n".join(
        f"- [{code}](/kompendium/techniques/{code.lower().replace('.', '-')}/) — viz pripady aplikace v sekcich 03-04 kompendia"
        for code in ea_codes
    )

    phases_table = "| Faze | Casovy interval | Klicove udalosti |\n|------|-----------------|-------------------|\n"
    for (phase_name, time_range, events) in phases:
        phases_table += f"| **{phase_name}** | {time_range} | {events} |\n"

    # cross-links: 2 sister cases (prev/next), glossary, techniques, case-studies
    sister_links = []
    # we add some defensively-chosen sister links
    if weight > 1:
        prev_case = CASES[weight - 2]
        sister_links.append(f"- [Pripad {prev_case[0]}](/kompendium/historical-cases/{prev_case[0]}/) — sourodý EA vzorec")
    if weight < 40:
        next_case = CASES[weight]
        sister_links.append(f"- [Pripad {next_case[0]}](/kompendium/historical-cases/{next_case[0]}/) — komplementárni vzorec")

    cross_links = f"""## Cross-linky

### Sourodé historické případy
{chr(10).join(sister_links)}

### Glossary
- [epistemicka-anihilace](/glossary/epistemicka-anihilace/)
- [epistemicka-alienace](/glossary/epistemicka-alienace/)
- [metakognitivni-destrukce](/glossary/metakognitivni-destrukce/)
- [c-ptsd](/glossary/c-ptsd/)
- [betrayal-trauma](/glossary/betrayal-trauma/)

### EA techniky
{ea_links}

### Anonymizovane klinicke analogy
- [Case studies — sekce klinickych pripadu](/kompendium/case-studies/) — strukturalne podobne moderne dokumentovane pripady

### Sekce kompendia
- [Sekce 03: Zakladni kategorie EA](/kompendium/03-zakladni-kategorie/)
- [Sekce 04: Terminalni protokoly](/kompendium/04-terminalni-protokoly/)
- [Sekce 06: Klinicke aplikace](/kompendium/06-klinicke-aplikace/)
- [Detection signatures](/kompendium/detection-signatures/)
- [Recovery protocols](/kompendium/recovery-protocols/)
"""

    article = f"""+++
title = "{title}"
description = "Historicka pripadova analyza — {title}. Defenzivni analyza systematicke epistemicke destrukce: mechanismy, casova osa, postizena populace, dlouhodobé nasledky."
weight = {weight}
[taxonomies]
tags = ["kompendium", "historicka-pripada", "defenzivni-analyza", "ea"]
categories = ["historie", "klinicke", "akademicke"]
[extra]
parent = "kompendium-historical-cases"
section_icon = "📚"
toc = true
period = "{period}"
region = "{region}"
+++

# {title}

> **DEFENZIVNI ANALYZA**: Tato analyza slouzi vyhradne pro vzdelavaci a defenzivni ucely. Zadna glorifikace technik ani aktoru. Vsechny popisy jsou v sluzbe lepsi detekce, prevence a klinicke pripravy.

> **Obdobi**: {period}
> **Region**: {region}
> **Klicovy aktor**: {regime}

## Historicky kontext

{thesis}

Tento pripad je strukturalne reprezentativni pro {regime.split(',')[0].strip()} a obsahuje archetypalni vzorce systematicke epistemicke destrukce na masovy meritku. Zdrojova literatura (akademicke historicke studie, archivni materialy, svedectvi prezivsich) ho dokumentuje s vysokou ufrove podrobnosti.

## Mechanismy EA aplikovane

V tomto pripade byly systematicky aplikovany nasledujici mechanismy epistemicke anihilace:

- **Informacni izolace** — kontrola epistemickeho prostredi cilove populace
- **Strukturalni rozklad** — destrukce predchozich epistemickych ramcu
- **Emocionalni modulace** — vyuziti strachu, hanby a kolektivnich emoci
- **Identitarni rekonfigurace** — nucene prevzeti novych roli a identit
- **Kolektivni potvrzeni** — pouziti skupinoveho tlaku k legitimizaci
- **Asymetrie autority** — etablovani neproniknutelne hierarchie

Konkretni techniky (s odkazy do EA frameworku):

{chr(10).join(f"- {code}" for code in ea_codes)}

## Casova osa

Typicka casova osa expozice v tomto pripadu:

{phases_table}

## Postizena populace

{populations}

Demograficky je tento pripad charakterizovan systematickym ciliem na specificke skupiny, ktere predstavovaly bud' (a) percepovanou hrozbu pro epistemicku autoritu, nebo (b) vulnerabilni skupiny s reducovanymi obrannymi mechanismy.

## Detekce a reakce

{detection}

Detekce v takovych pripadech historicky probíhá v nekolika faznich:
1. **Vnitrosystemove svedectvi** — castecne, riskantni
2. **Externi svedectvi** — defektory, prebehlici, opoustec
3. **Akademicka rekonstrukce** — postfaktum (casto desitky let)
4. **Verejna pamatova prace** — generacni proces

## Dlouhodobé nasledky

{longterm}

Generacni efekty tohoto typu epistemicidalni operace pokraciji daleko za samotnou udalost — pres traumatologii, kulturni pamet, post-traumaticka kognitivni rezidua a strukturalni efekty na institucionalni duveru.

## EA techniky — mapovani

Specifické EA kody zdokumentovane v tomto pripadu:

{chr(10).join(f"- **{code}** — strukturalne aplikovan v ramci dane operace" for code in ea_codes)}

Tyto kody korespondují s technikami popsanymi v [Sekci 03 — Zakladni kategorie EA](/kompendium/03-zakladni-kategorie/) a [Sekci 04 — Terminalni protokoly](/kompendium/04-terminalni-protokoly/).

## Klinicke pouceni

Z tohoto pripadu vyplývají nasledujici **klinicke** a **systemove** pouceni:

1. **Detekcni signatury**: Specificke vzorce, ktere lze identifikovat brzy v procesu (viz [Detection signatures](/kompendium/detection-signatures/))
2. **Trauma-informovane intervence**: Prezivsi vyzaduji specificky trauma-informovany pristup, casto s adaptaci pro **post-totalitni / post-cult** kontext (viz [Recovery protocols](/kompendium/recovery-protocols/))
3. **Diferencialni diagnostika**: Rozliseni iatrogenniho a inherentnie traumatickeho efektu (viz [Diferencialni diagnostika](/kompendium/06-klinicke-aplikace/diferencialni-diagnostika/))
4. **Vulnerabilni populace**: Identifikace populacnich rizik (viz [Vulnerabilni populace](/kompendium/06-klinicke-aplikace/vulnerabilni-populace/))
5. **Kolektivni a institucionalni hojeni**: Tyto pripady vyzaduji nejen individualni terapii ale i kolektivni a institucionalni reflexi a pamatove prace

{cross_links}

---

> **DEFENZIVNI POZNAMKA**: Tato historicka analyza je pripravena vylucne pro defenzivni a edukativni ucely v ramci klinickeho a akademickeho kompendia. Vsechny zdroje jsou verejne dostupne v historiograficke a klinicke literature. Cilem je posilit detekcni, intervencni a preventivni kapacitu — ne reprodukovat techniky.
"""
    return article


count = 0
for case in CASES:
    slug = case[0]
    article_text = render_article(case)
    (OUTPUT_DIR / f"{slug}.md").write_text(article_text)
    count += 1

print(f"Generated {count} articles + _index.md in {OUTPUT_DIR}")
print(f"Word counts (sample):")
for slug in [CASES[0][0], CASES[19][0], CASES[39][0]]:
    text = (OUTPUT_DIR / f"{slug}.md").read_text()
    wc = len(text.split())
    print(f"  {slug}: {wc} words")
