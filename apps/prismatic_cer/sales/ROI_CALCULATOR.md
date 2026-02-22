# Prismatic CER - ROI Kalkulacka

## Vypocet navratnosti investice do CER compliance platformy

---

### KROK 1: Zadejte parametry Vasi spolecnosti

| Parametr | Vase hodnota | Priklad |
|----------|--------------|---------|
| **Pocet zamestnancu k provereni** | ______ | 200 |
| **Pocet novych zamestnancu rocne** | ______ | 30 |
| **Pocet dodavatelu k provereni** | ______ | 50 |
| **Pocet novych dodavatelu rocne** | ______ | 15 |
| **Hodinova sazba compliance pracovnika** | ______ Kc | 500 Kc |
| **Hodinova sazba manazerska** | ______ Kc | 800 Kc |

---

### KROK 2: Aktualni naklady (bez Prismatic)

#### A) Provereni zamestnancu

| Polozka | Vypocet | Hodnota |
|---------|---------|---------|
| Cas na provereni 1 zamestnance | 2 hodiny | |
| Celkovy cas rocne | [Pocet zamestnancu + novych] x 2 hod | ______ hodin |
| Naklady na provereni | Celkovy cas x hodinova sazba | ______ Kc |

**Priklad**: (200 + 30) x 2 hod x 500 Kc = **230,000 Kc**

#### B) Due diligence dodavatelu

| Polozka | Vypocet | Hodnota |
|---------|---------|---------|
| Cas na vetting 1 dodavatele (interni) | 8 hodin | |
| Externi due diligence (pokud vyuzivate) | 5,000 Kc / dodavatel | |
| Celkovy cas rocne | [Pocet dodavatelu + novych] x 8 hod | ______ hodin |
| Interni naklady | Celkovy cas x hodinova sazba | ______ Kc |
| Externi naklady | Pocet x 5,000 Kc | ______ Kc |
| **Celkove naklady due diligence** | Interni + Externi | ______ Kc |

**Priklad**: (50 + 15) x 8 hod x 500 Kc = 260,000 Kc (interni)
65 x 5,000 Kc = 325,000 Kc (externi)
**Celkem: 585,000 Kc** (nebo jen interni pokud nemate externi)

#### C) Cas compliance managera

| Polozka | Vypocet | Hodnota |
|---------|---------|---------|
| % casu venovanemu CER compliance | ______ % | 20% |
| Rocni plat compliance managera | ______ Kc | 900,000 Kc |
| Naklady CER compliance casu | % x plat | ______ Kc |

**Priklad**: 20% x 900,000 Kc = **180,000 Kc**

#### D) Riziko pokuty

| Polozka | Vypocet | Hodnota |
|---------|---------|---------|
| Pravdepodobnost kontroly NUKIB | ______ % | 20% |
| Pravdepodobnost nalezu nedostatku | ______ % | 50% |
| Prumerna pokuta | ______ Kc | 2,000,000 Kc |
| Ocekavana hodnota pokuty | prob. kontroly x prob. nalezu x pokuta | ______ Kc |

**Priklad**: 20% x 50% x 2,000,000 Kc = **200,000 Kc**

#### E) CELKOVE AKTUALNI NAKLADY

| Polozka | Hodnota |
|---------|---------|
| Provereni zamestnancu | ______ Kc |
| Due diligence dodavatelu | ______ Kc |
| Cas compliance managera | ______ Kc |
| Riziko pokuty | ______ Kc |
| **CELKEM ROCNE** | **______ Kc** |

**Priklad**: 230,000 + 260,000 + 180,000 + 200,000 = **870,000 Kc**
(nebo s externimi due diligence: 230,000 + 585,000 + 180,000 + 200,000 = **1,195,000 Kc**)

---

### KROK 3: Naklady s Prismatic

#### A) Vyberte tarif

| Tarif | Mesicne | Rocne | Pro koho |
|-------|---------|-------|----------|
| Starter | 1,500 Kc | 15,000 Kc | <20 zamestnancu |
| SMB | 3,000 Kc | 30,000 Kc | 20-100 zamestnancu |
| Mid-Market | 10,000 Kc | 100,000 Kc | 100-500 zamestnancu |
| Enterprise | 25,000 Kc | 250,000 Kc | 500+ zamestnancu |

**Vas tarif**: ______ | **Rocni cena**: ______ Kc

#### B) Dodatecne naklady

| Polozka | Vypocet | Hodnota |
|---------|---------|---------|
| Dalsi screening nad limit | (pocet - limit) x 50 Kc | ______ Kc |
| Dalsi vetting nad limit | (pocet - limit) x 200 Kc | ______ Kc |
| Kontinualni monitoring | pocet entit x 100 Kc/mesic x 12 | ______ Kc |
| **Dodatecne naklady** | | ______ Kc |

#### C) Zbyvajici interni naklady

| Polozka | Hodnota |
|---------|---------|
| Cas compliance managera (snizeno o 75%) | ______ Kc |

**Priklad**: 180,000 Kc x 25% = **45,000 Kc**

#### D) Snizene riziko pokuty

| Polozka | Hodnota |
|---------|---------|
| Snizena pravdepodobnost nalezu (5% misto 50%) | |
| Ocekavana hodnota pokuty | 20% x 5% x 2,000,000 Kc = ______ Kc |

**Priklad**: **20,000 Kc**

#### E) CELKOVE NAKLADY S PRISMATIC

| Polozka | Hodnota |
|---------|---------|
| Predplatne Prismatic | ______ Kc |
| Dodatecne naklady | ______ Kc |
| Zbyvajici interni naklady | ______ Kc |
| Snizene riziko pokuty | ______ Kc |
| **CELKEM ROCNE** | **______ Kc** |

**Priklad (Mid-Market)**: 100,000 + 0 + 45,000 + 20,000 = **165,000 Kc**

---

### KROK 4: Vypocet ROI

| Metrika | Vypocet | Hodnota |
|---------|---------|---------|
| Celkove aktualni naklady | Z kroku 2E | ______ Kc |
| Celkove naklady s Prismatic | Z kroku 3E | ______ Kc |
| **ROCNI USPORA** | Aktualni - Prismatic | **______ Kc** |
| **ROI** | (Uspora / Naklady Prismatic) x 100 | **______ %** |
| **Navratnost investice** | (Naklady Prismatic / Uspora) x 365 | **______ dni** |

**Priklad**:
- Rocni uspora: 870,000 - 165,000 = **705,000 Kc**
- ROI: (705,000 / 100,000) x 100 = **705%**
- Navratnost: (100,000 / 705,000) x 365 = **52 dni**

---

### SOUHRN VASEHO ROI

```
+--------------------------------------------------+
|                                                  |
|  ROCNI USPORA:        _____________ Kc           |
|                                                  |
|  ROI:                 _____________ %            |
|                                                  |
|  NAVRATNOST:          _____________ dni          |
|                                                  |
+--------------------------------------------------+
```

---

### Dodatecne benefity (tezko kvantifikovatelne)

| Benefit | Popis |
|---------|-------|
| **Kompletni auditni stopa** | Pripravenost na kontroly NUKIB bez stresu |
| **Konzistence** | Kazde provereni probehne stejne, zadne lidske chyby |
| **Rychlost** | Rozhodnuti behem minut, ne dni |
| **Proaktivita** | Vite o problemech drive nez vzniknou skody |
| **Skalovatelnost** | Rust firmy neznama rust nakladu na compliance |
| **Management klid** | Certitude ze compliance je zajistena |

---

### Dalsi krok

Chcete overi ROI na vasich realnych datech?

**Nabizime bezplatnou konzultaci:**

1. 30-minutovy hovor k analyze vasich aktualnich procesu
2. Presna kalkulace ROI na zaklade vasich cisel
3. Demo platformy na vasem dodavateli
4. Navrh implementace

**Kontakt:**
- Email: sales@prismatic.cz
- Tel: +420 XXX XXX XXX
- Web: prismatic.cz/cer/roi

---

*ROI Kalkulacka v1.0*
*Prismatic CER Compliance Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
