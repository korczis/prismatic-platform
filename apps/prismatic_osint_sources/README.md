# Prismatic OSINT Sources — Kolekce OSINT adaptérů

## 🇨🇿 Manažerské shrnutí

Tato aplikace obsahuje source adapter implementace a registry pro Prismatic OSINT ekosystém. Cílová kapacita: 27 000+ intelligence source definitions a 50+ koncrétních adaptérů. Doplňuje prismatic_osint_core (framework + behaviour + registry), zatímco prismatic_osint_sources poskytuje konkrétní implementace.

V praxi: aplikace organizuje adaptéry podle kategorie — Czech (ARES, Justice, ISIR, ČÚZK, sbírka zákonů), Global (Shodan, VirusTotal, Censys, Hunter.io), Sanctions (EU, OFAC SDN, UN), EU institucionální (Parliament, Commission, ECJ), UK (Companies House), US (SEC EDGAR), Universal (Email Intelligence, WHOIS). Každý adaptér implementuje `PrismaticOsintCore.Behaviours.Source` s povinným search/get_details/health_check/rate_limit_info.

Source Registry udržuje 27K+ source definitions s metadata (name, category, query_template, rate_limit, adapter, reliability, cost, requires_auth). Loader inicializuje all sources při startup, dispatcher routuje requests k vhodnému adaptéru, telemetry monitoruje usage napříč adaptéry. Cross-pillar s prismatic_osint_core (framework), prismatic_meta_registry (cross-system queries), prismatic_dd (DD investigations).

Adaptery jsou rozděleny do několika kategorií podle geografie a typu. **České právní zdroje** zahrnují ARES (registr ekonomických subjektů), Justice.cz (obchodní rejstřík), ISIR (insolvenční rejstřík), ČÚZK (katastr nemovitostí), Sbírka listin (účetní závěrky), Hlídač státu (veřejné zakázky), NS (Nejvyšší soud). **Globální zdroje** pokrývají Shodan (síťová exposure), VirusTotal (malware analytics), Censys (internet scan), Hunter.io (email discovery), SecurityTrails (DNS history), Have I Been Pwned (breach databáze). **Sanctions zdroje** zahrnují EU sanctions list, OFAC SDN list, UN consolidated list. **EU institucionální** pokrývají Parliament, Commission, ECJ judgments, EUR-Lex legal database, Tenders Electronic Daily.

Každý adaptér implementuje povinné callbacks: search(query, opts) pro vyhledávání, get_details(id, opts) pro detail entity, health_check() pro monitoring, rate_limit_info() pro quota tracking. Standardní rate limiting je vynucen na úrovni adaptéru — některé zdroje mají přísné limity (Shodan 100 req/min), jiné jsou volnější (ARES bez auth limit). Pro authenticated zdroje aplikace spravuje API klíče přes prismatic_secrets. Pro každý zdroj se vede audit trail (kdo kdy co dotázal) podle GITL pillaru — pro forenzní analýzu pozdější.

Operativně se vlastní zdroje připojují přes simple registration: vývojář vytvoří modul implementující behaviour, registruje ho přes register_tool/1 ve startup hooku, a platforma automaticky zahrne nový zdroj do dispatcher routing. Self-registration pattern znamená, že žádný globální seznam není třeba ručně udržovat — registry je dynamicky budována při startu z modulů, které ji deklarují. Cross-pillar synergy s NCLB (každé tvrzení agentu evidence-backed přes citation), TACH (každý adapter má test), DOCS (každý má @moduledoc + @spec), OTEL (telemetry events na každý dotaz).

## Original English content

## Abstract

Source adapter implementations and registry for Prismatic OSINT ecosystem with 27,000+ intelligence source definitions.



[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Quality](https://img.shields.io/badge/quality-100%2F100-brightgreen.svg)]()
[![Adapters](https://img.shields.io/badge/adapters-120-blue.svg)]()
[![Categories](https://img.shields.io/badge/categories-7-orange.svg)]()

**Production-Ready OSINT Intelligence Adapters for Prismatic Platform**

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Overview

`prismatic_osint_sources` provides **120 production-ready OSINT adapters** across **7 geographic/functional categories** implementing the `PrismaticOsintCore.Behaviours.Provider` behaviour. Each adapter delivers real intelligence data with comprehensive telemetry, rate limiting, and structured findings.

**NO STUBS. NO MOCKS. WEAPON-GRADE PRODUCTION CODE.**

---

## Quick Navigation

| Category | Count | Description |
|----------|-------|-------------|
| [Czech Republic](#czech-republic-adapters-28) | 28 | Czech government registries and databases |
| [Global](#global-adapters-84) | 84 | Worldwide OSINT providers |
| [EU](#eu-adapters-1) | 1 | European Union registries |
| [Sanctions](#sanctions-adapters-3) | 3 | International sanctions lists |
| [UK](#uk-adapters-1) | 1 | United Kingdom registries |
| [US](#us-adapters-1) | 1 | United States registries |
| [Universal](#universal-adapters-2) | 2 | Cross-domain adapters |

---

## Czech Republic Adapters (28)

Czech government registries, business databases, and regulatory sources.

| Adapter | Module | Source | Description | Cross-Reference |
|---------|--------|--------|-------------|-----------------|
| **ARES** | [`ares.ex`](lib/prismatic_osint_sources/adapters/czech/ares.ex) | mfcr.cz | Business Registry (ICO lookup) | [ISIR](#isir), [Justice](#justice), [RZP](#rzp) |
| **CEDR** | [`cedr.ex`](lib/prismatic_osint_sources/adapters/czech/cedr.ex) | cedr.mfcr.cz | Central Register of Subsidies | [SZIF](#szif), [Verejne Zakazky](#verejne-zakazky) |
| **CNB** | [`cnb.ex`](lib/prismatic_osint_sources/adapters/czech/cnb.ex) | cnb.cz | Czech National Bank lists | [SUKL](#sukl), [ERU](#eru) |
| **Commercial Register** | [`commercial_register.ex`](lib/prismatic_osint_sources/adapters/czech/commercial_register.ex) | or.justice.cz | Company registration data | [Justice](#justice), [ARES](#ares), [OR Registry](#or-registry) |
| **Commercial Register Fallback** | [`commercial_register_fallback.ex`](lib/prismatic_osint_sources/adapters/czech/commercial_register_fallback.ex) | Multiple | Fallback routing for OR | [Commercial Register](#commercial-register), [Smart Router](#smart-router) |
| **Court Cases** | [`court_cases.ex`](lib/prismatic_osint_sources/adapters/czech/court_cases.ex) | justice.cz | Court proceedings lookup | [ISIR](#isir), [Executors](#executors) |
| **CTU** | [`ctu.ex`](lib/prismatic_osint_sources/adapters/czech/ctu.ex) | ctu.cz | Telecom Authority registers | [ERU](#eru), [CNB](#cnb) |
| **CUZK** | [`cuzk.ex`](lib/prismatic_osint_sources/adapters/czech/cuzk.ex) | cuzk.cz | Land Registry (cadastre) | [Commercial Register](#commercial-register), [RES](#res) |
| **Datove Schranky** | [`datove_schranky.ex`](lib/prismatic_osint_sources/adapters/czech/datove_schranky.ex) | mojedatovaschranka.cz | Data box lookup | [ARES](#ares), [Commercial Register](#commercial-register) |
| **DPH** | [`dph.ex`](lib/prismatic_osint_sources/adapters/czech/dph.ex) | mfcr.cz | VAT payer registry | [Nespolehlivy Platce](#nespolehlivy-platce), [ARES](#ares) |
| **ERU** | [`eru.ex`](lib/prismatic_osint_sources/adapters/czech/eru.ex) | eru.cz | Energy Regulatory Office | [CTU](#ctu), [CNB](#cnb) |
| **Executors** | [`executors.ex`](lib/prismatic_osint_sources/adapters/czech/executors.ex) | exekutorskakomora.cz | Executor registry | [ISIR](#isir), [Court Cases](#court-cases) |
| **Hlidac Statu** | [`hlidac_statu.ex`](lib/prismatic_osint_sources/adapters/czech/hlidac_statu.ex) | hlidacstatu.cz | Government watchdog data | [Registr Smluv](#registr-smluv), [Verejne Zakazky](#verejne-zakazky) |
| **ISIR** | [`isir.ex`](lib/prismatic_osint_sources/adapters/czech/isir.ex) | isir.justice.cz | Insolvency Registry | [Court Cases](#court-cases), [Executors](#executors), [ARES](#ares) |
| **ISVS** | [`isvs.ex`](lib/prismatic_osint_sources/adapters/czech/isvs.ex) | szrcr.cz | Information Systems Registry | [Datove Schranky](#datove-schranky), [ARES](#ares) |
| **Justice** | [`justice.ex`](lib/prismatic_osint_sources/adapters/czech/justice.ex) | justice.cz | Justice ministry portal | [Commercial Register](#commercial-register), [ISIR](#isir), [Court Cases](#court-cases) |
| **ML Intelligence** | [`ml_intelligence.ex`](lib/prismatic_osint_sources/adapters/czech/ml_intelligence.ex) | Internal | ML-powered registry routing | [Smart Router](#smart-router), [OR Registry](#or-registry) |
| **Nespolehlivy Platce** | [`nespolehlivy_platce.ex`](lib/prismatic_osint_sources/adapters/czech/nespolehlivy_platce.ex) | mfcr.cz | Unreliable VAT payers | [DPH](#dph), [ARES](#ares) |
| **OR Registry** | [`or_registry.ex`](lib/prismatic_osint_sources/adapters/czech/or_registry.ex) | or.justice.cz | Commercial Register parser | [Commercial Register](#commercial-register), [Justice](#justice) |
| **Registr Smluv** | [`registr_smluv.ex`](lib/prismatic_osint_sources/adapters/czech/registr_smluv.ex) | smlouvy.gov.cz | Contract Registry | [Hlidac Statu](#hlidac-statu), [Verejne Zakazky](#verejne-zakazky), [CEDR](#cedr) |
| **Rejstrik Firem** | [`rejstrik_firem.ex`](lib/prismatic_osint_sources/adapters/czech/rejstrik_firem.ex) | rejstrik-firem.kurzy.cz | Business directory | [ARES](#ares), [Commercial Register](#commercial-register) |
| **RES** | [`res.ex`](lib/prismatic_osint_sources/adapters/czech/res.ex) | czso.cz | Statistical Business Registry | [ARES](#ares), [CUZK](#cuzk) |
| **RZP** | [`rzp.ex`](lib/prismatic_osint_sources/adapters/czech/rzp.ex) | rzp.cz | Trade Registry | [ARES](#ares), [Commercial Register](#commercial-register) |
| **Smart Router** | [`smart_router.ex`](lib/prismatic_osint_sources/adapters/czech/smart_router.ex) | Internal | Intelligent source routing | [ML Intelligence](#ml-intelligence), [Commercial Register Fallback](#commercial-register-fallback) |
| **SUKL** | [`sukl.ex`](lib/prismatic_osint_sources/adapters/czech/sukl.ex) | sukl.cz | Drug Administration | [CNB](#cnb), [ERU](#eru) |
| **SZIF** | [`szif.ex`](lib/prismatic_osint_sources/adapters/czech/szif.ex) | szif.cz | Agricultural subsidies | [CEDR](#cedr), [Registr Smluv](#registr-smluv) |
| **UOHS** | [`uohs.ex`](lib/prismatic_osint_sources/adapters/czech/uohs.ex) | uohs.cz | Competition Authority | [Verejne Zakazky](#verejne-zakazky), [Registr Smluv](#registr-smluv) |
| **Verejne Zakazky** | [`verejne_zakazky.ex`](lib/prismatic_osint_sources/adapters/czech/verejne_zakazky.ex) | vestnik.gov.cz | Public Procurement | [Registr Smluv](#registr-smluv), [UOHS](#uohs), [CEDR](#cedr) |

### Czech Adapter Dependency Graph

```elixir
ARES ─────────────┬── ISIR ─── Executors
                  │            └── Court Cases
                  ├── Justice ─── Commercial Register ─── OR Registry
                  │                      └── Datove Schranky
                  ├── RZP
                  └── RES ─── CUZK

CNB ──────────────┬── SUKL
                  ├── ERU ─── CTU
                  └── DPH ─── Nespolehlivy Platce

Registr Smluv ────┬── Hlidac Statu
                  ├── Verejne Zakazky ─── UOHS
                  └── CEDR ─── SZIF

Smart Router ─────┬── ML Intelligence
                  └── Commercial Register Fallback
```text

---

## Global Adapters (84)

Worldwide OSINT providers organized by intelligence domain.

### Threat Intelligence (12)

| Adapter | Module | API | Description | Cross-Reference |
|---------|--------|-----|-------------|-----------------|
| **AbuseIPDB** | [`abuseipdb.ex`](lib/prismatic_osint_sources/adapters/global/abuseipdb.ex) | Key | IP abuse reports | [GreyNoise](#greynoise), [Spamhaus](#spamhaus) |
| **AlienVault OTX** | [`alienvault_otx.ex`](lib/prismatic_osint_sources/adapters/global/alienvault_otx.ex) | Key | Threat Exchange pulses | [Pulsedive](#pulsedive), [ThreatFox](#threatfox) |
| **GreyNoise** | [`greynoise.ex`](lib/prismatic_osint_sources/adapters/global/greynoise.ex) | Key | Internet noise analysis | [Shodan](#shodan), [Censys](#censys) |
| **Malware Bazaar** | [`malware_bazaar.ex`](lib/prismatic_osint_sources/adapters/global/malware_bazaar.ex) | Free | Malware samples | [VirusTotal](#virustotal), [ThreatFox](#threatfox) |
| **PhishTank** | [`phishtank.ex`](lib/prismatic_osint_sources/adapters/global/phishtank.ex) | Key | Phishing verification | [URLhaus](#urlhaus), [Google Safe Browsing](#google-safe-browsing) |
| **Pulsedive** | [`pulsedive.ex`](lib/prismatic_osint_sources/adapters/global/pulsedive.ex) | Key | IOC enrichment | [AlienVault OTX](#alienvault-otx), [ThreatCrowd](#threatcrowd) |
| **Spamhaus** | [`spamhaus.ex`](lib/prismatic_osint_sources/adapters/global/spamhaus.ex) | DNS | DNSBL checking | [AbuseIPDB](#abuseipdb), [Team Cymru](#team-cymru) |
| **ThreatCrowd** | [`threatcrowd.ex`](lib/prismatic_osint_sources/adapters/global/threatcrowd.ex) | Free | Domain/IP intel | [Pulsedive](#pulsedive), [Robtex](#robtex) |
| **ThreatFox** | [`threatfox.ex`](lib/prismatic_osint_sources/adapters/global/threatfox.ex) | Free | IOC sharing | [Malware Bazaar](#malware-bazaar), [URLhaus](#urlhaus) |
| **URLhaus** | [`urlhaus.ex`](lib/prismatic_osint_sources/adapters/global/urlhaus.ex) | Free | Malicious URLs | [PhishTank](#phishtank), [ThreatFox](#threatfox) |
| **URLScan** | [`urlscan.ex`](lib/prismatic_osint_sources/adapters/global/urlscan.ex) | Key | Website scanning | [VirusTotal](#virustotal), [Google Safe Browsing](#google-safe-browsing) |
| **VirusTotal** | [`virustotal.ex`](lib/prismatic_osint_sources/adapters/global/virustotal.ex) | Key | Multi-AV scanning | [URLScan](#urlscan), [Malware Bazaar](#malware-bazaar) |

### IP/Network Intelligence (13)

| Adapter | Module | API | Description | Cross-Reference |
|---------|--------|-----|-------------|-----------------|
| **BGPView** | [`bgpview.ex`](lib/prismatic_osint_sources/adapters/global/bgpview.ex) | Free | BGP/ASN data | [RIPEstat](#ripestat), [Team Cymru](#team-cymru) |
| **BinaryEdge** | [`binaryedge.ex`](lib/prismatic_osint_sources/adapters/global/binaryedge.ex) | Key | Internet scanning | [Shodan](#shodan), [Censys](#censys) |
| **Censys** | [`censys.ex`](lib/prismatic_osint_sources/adapters/global/censys.ex) | Key | Asset discovery | [Shodan](#shodan), [BinaryEdge](#binaryedge) |
| **IP2Location** | [`ip2location.ex`](lib/prismatic_osint_sources/adapters/global/ip2location.ex) | Key | Geolocation + proxy | [MaxMind](#maxmind), [IPInfo](#ipinfo) |
| **IPData** | [`ipdata.ex`](lib/prismatic_osint_sources/adapters/global/ipdata.ex) | Key | IP enrichment | [IPInfo](#ipinfo), [IPStack](#ipstack) |
| **IPInfo** | [`ipinfo.ex`](lib/prismatic_osint_sources/adapters/global/ipinfo.ex) | Key | Geolocation/ASN | [IPData](#ipdata), [MaxMind](#maxmind) |
| **IPQualityScore** | [`ipqualityscore.ex`](lib/prismatic_osint_sources/adapters/global/ipqualityscore.ex) | Key | Fraud scoring | [AbuseIPDB](#abuseipdb), [IPInfo](#ipinfo) |
| **IPStack** | [`ipstack.ex`](lib/prismatic_osint_sources/adapters/global/ipstack.ex) | Key | Geolocation | [IPInfo](#ipinfo), [IPData](#ipdata) |
| **MaxMind** | [`maxmind.ex`](lib/prismatic_osint_sources/adapters/global/maxmind.ex) | Key | GeoIP database | [IP2Location](#ip2location), [IPInfo](#ipinfo) |
| **ONYPHE** | [`onyphe.ex`](lib/prismatic_osint_sources/adapters/global/onyphe.ex) | Key | Cyber threat intel | [Shodan](#shodan), [Censys](#censys) |
| **RIPEstat** | [`ripestat.ex`](lib/prismatic_osint_sources/adapters/global/ripestat.ex) | Free | RIPE NCC data | [BGPView](#bgpview), [Team Cymru](#team-cymru) |
| **Shodan** | [`shodan.ex`](lib/prismatic_osint_sources/adapters/global/shodan.ex) | Key | Device search | [Censys](#censys), [BinaryEdge](#binaryedge), [ZoomEye](#zoomeye) |
| **Team Cymru** | [`team_cymru.ex`](lib/prismatic_osint_sources/adapters/global/team_cymru.ex) | DNS | IP-to-ASN | [BGPView](#bgpview), [RIPEstat](#ripestat) |
| **ZoomEye** | [`zoomeye.ex`](lib/prismatic_osint_sources/adapters/global/zoomeye.ex) | Key | Cyberspace search | [Shodan](#shodan), [Censys](#censys) |

### Domain/DNS Intelligence (8)

| Adapter | Module | API | Description | Cross-Reference |
|---------|--------|-----|-------------|-----------------|
| **crt.sh** | [`crtsh.ex`](lib/prismatic_osint_sources/adapters/global/crtsh.ex) | Free | Certificate Transparency | [SSLMate](#sslmate), [SecurityTrails](#securitytrails) |
| **DNSDumpster** | [`dnsdumpster.ex`](lib/prismatic_osint_sources/adapters/global/dnsdumpster.ex) | Free | DNS recon | [SecurityTrails](#securitytrails), [Robtex](#robtex) |
| **DomainBigData** | [`domainbigdata.ex`](lib/prismatic_osint_sources/adapters/global/domainbigdata.ex) | Free | Reverse WHOIS | [WHOISology](#whoisology), [ViewDNS](#viewdns) |
| **PassiveTotal** | [`passivetotal.ex`](lib/prismatic_osint_sources/adapters/global/passivetotal.ex) | Key | Passive DNS | [SecurityTrails](#securitytrails), [Robtex](#robtex) |
| **Robtex** | [`robtex.ex`](lib/prismatic_osint_sources/adapters/global/robtex.ex) | Free | DNS analysis | [DNSDumpster](#dnsdumpster), [ThreatCrowd](#threatcrowd) |
| **SecurityTrails** | [`securitytrails.ex`](lib/prismatic_osint_sources/adapters/global/securitytrails.ex) | Key | Historical DNS | [PassiveTotal](#passivetotal), [crt.sh](#crtsh) |
| **ViewDNS** | [`viewdns.ex`](lib/prismatic_osint_sources/adapters/global/viewdns.ex) | Key | DNS tools | [DomainBigData](#domainbigdata), [Robtex](#robtex) |
| **WHOISology** | [`whoisology.ex`](lib/prismatic_osint_sources/adapters/global/whoisology.ex) | Key | WHOIS history | [DomainBigData](#domainbigdata), [ViewDNS](#viewdns) |

### Email/Social Intelligence (8)

| Adapter | Module | API | Description | Cross-Reference |
|---------|--------|-----|-------------|-----------------|
| **Clearbit** | [`clearbit.ex`](lib/prismatic_osint_sources/adapters/global/clearbit.ex) | Key | Person/company enrichment | [FullContact](#fullcontact), [Hunter](#hunter) |
| **DeHashed** | [`dehashed.ex`](lib/prismatic_osint_sources/adapters/global/dehashed.ex) | Key | Breach database | [HIBP](#hibp), [Intelligence X](#intelligence-x) |
| **EmailRep** | [`emailrep.ex`](lib/prismatic_osint_sources/adapters/global/emailrep.ex) | Key | Email reputation | [Hunter](#hunter), [HIBP](#hibp) |
| **FullContact** | [`fullcontact.ex`](lib/prismatic_osint_sources/adapters/global/fullcontact.ex) | Key | Identity resolution | [Clearbit](#clearbit), [Pipl](#pipl) |
| **HIBP** | [`hibp.ex`](lib/prismatic_osint_sources/adapters/global/hibp.ex) | Key | Breach checking | [DeHashed](#dehashed), [Intelligence X](#intelligence-x) |
| **Hunter** | [`hunter.ex`](lib/prismatic_osint_sources/adapters/global/hunter.ex) | Key | Email finder | [Clearbit](#clearbit), [EmailRep](#emailrep) |
| **Pipl** | [`pipl.ex`](lib/prismatic_osint_sources/adapters/global/pipl.ex) | Key | People search | [FullContact](#fullcontact), [Clearbit](#clearbit) |
| **Social Searcher** | [`social_searcher.ex`](lib/prismatic_osint_sources/adapters/global/social_searcher.ex) | Key | Social monitoring | [Pipl](#pipl), [FullContact](#fullcontact) |

### Code/Vulnerability Intelligence (7)

| Adapter | Module | API | Description | Cross-Reference |
|---------|--------|-----|-------------|-----------------|
| **Exploit-DB** | [`exploit_db.ex`](lib/prismatic_osint_sources/adapters/global/exploit_db.ex) | Free | Exploit database | [NVD](#nvd), [Snyk](#snyk) |
| **GitHub Code** | [`github_code.ex`](lib/prismatic_osint_sources/adapters/global/github_code.ex) | Key | Code search | [GitLab Code](#gitlab-code), [PublicWWW](#publicwww) |
| **GitLab Code** | [`gitlab_code.ex`](lib/prismatic_osint_sources/adapters/global/gitlab_code.ex) | Key | Project search | [GitHub Code](#github-code) |
| **NPM Registry** | [`npm_registry.ex`](lib/prismatic_osint_sources/adapters/global/npm_registry.ex) | Free | NPM packages | [PyPI](#pypi), [Snyk](#snyk) |
| **NVD** | [`nvd.ex`](lib/prismatic_osint_sources/adapters/global/nvd.ex) | Free | NIST CVE database | [Exploit-DB](#exploit-db), [Snyk](#snyk) |
| **PyPI** | [`pypi.ex`](lib/prismatic_osint_sources/adapters/global/pypi.ex) | Free | Python packages | [NPM Registry](#npm-registry), [Snyk](#snyk) |
| **Snyk** | [`snyk.ex`](lib/prismatic_osint_sources/adapters/global/snyk.ex) | Key | Vulnerability intel | [NVD](#nvd), [NPM Registry](#npm-registry), [PyPI](#pypi) |

### Crypto/Blockchain Intelligence (10)

| Adapter | Module | API | Description | Cross-Reference |
|---------|--------|-----|-------------|-----------------|
| **Ahmia** | [`ahmia.ex`](lib/prismatic_osint_sources/adapters/global/ahmia.ex) | Free | Tor search | [Intelligence X](#intelligence-x) |
| **BitcoinAbuse** | [`bitcoinabuse.ex`](lib/prismatic_osint_sources/adapters/global/bitcoinabuse.ex) | Free | Scam reporting | [WalletExplorer](#walletexplorer), [Blockchain.com](#blockchaincom) |
| **Blockchain.com** | [`blockchain_com.ex`](lib/prismatic_osint_sources/adapters/global/blockchain_com.ex) | Free | Bitcoin lookup | [WalletExplorer](#walletexplorer), [Etherscan](#etherscan) |
| **Chainalysis** | [`chainalysis.ex`](lib/prismatic_osint_sources/adapters/global/chainalysis.ex) | Key | Blockchain compliance | [Elliptic](#elliptic), [Crystal Blockchain](#crystal-blockchain) |
| **CoinGecko** | [`coingecko.ex`](lib/prismatic_osint_sources/adapters/global/coingecko.ex) | Free | Market data | [CoinMarketCap](#coinmarketcap) |
| **CoinMarketCap** | [`coinmarketcap.ex`](lib/prismatic_osint_sources/adapters/global/coinmarketcap.ex) | Key | Market intel | [CoinGecko](#coingecko) |
| **Crystal Blockchain** | [`crystal_blockchain.ex`](lib/prismatic_osint_sources/adapters/global/crystal_blockchain.ex) | Key | Crypto compliance | [Chainalysis](#chainalysis), [Elliptic](#elliptic) |
| **Elliptic** | [`elliptic.ex`](lib/prismatic_osint_sources/adapters/global/elliptic.ex) | Key | Blockchain analytics | [Chainalysis](#chainalysis), [Crystal Blockchain](#crystal-blockchain) |
| **Etherscan** | [`etherscan.ex`](lib/prismatic_osint_sources/adapters/global/etherscan.ex) | Key | Ethereum explorer | [Blockchain.com](#blockchaincom) |
| **WalletExplorer** | [`walletexplorer.ex`](lib/prismatic_osint_sources/adapters/global/walletexplorer.ex) | Free | Wallet clustering | [Blockchain.com](#blockchaincom), [BitcoinAbuse](#bitcoinabuse) |

### Business Intelligence (10)

| Adapter | Module | API | Description | Cross-Reference |
|---------|--------|-----|-------------|-----------------|
| **Beneficial Ownership** | [`beneficial_ownership_registry.ex`](lib/prismatic_osint_sources/adapters/global/beneficial_ownership_registry.ex) | Free | UK UBO data | [OpenCorporates](#opencorporates), [Companies House](#companies-house) |
| **BuiltWith** | [`builtwith.ex`](lib/prismatic_osint_sources/adapters/global/builtwith.ex) | Key | Technology profiling | [PublicWWW](#publicwww), [SpyOnWeb](#spyonweb) |
| **Court Records** | [`court_records.ex`](lib/prismatic_osint_sources/adapters/global/court_records.ex) | Varies | Court lookup | [OpenCorporates](#opencorporates) |
| **Crunchbase** | [`crunchbase.ex`](lib/prismatic_osint_sources/adapters/global/crunchbase.ex) | Key | Startup/funding intel | [OpenCorporates](#opencorporates), [ZoomInfo](#zoominfo) |
| **Intelligence X** | [`intelligencex.ex`](lib/prismatic_osint_sources/adapters/global/intelligencex.ex) | Key | Dark web search | [DeHashed](#dehashed), [Ahmia](#ahmia) |
| **LinkedIn Sales Navigator** | [`linkedin_sales_navigator.ex`](lib/prismatic_osint_sources/adapters/global/linkedin_sales_navigator.ex) | Key | Professional intel | [ZoomInfo](#zoominfo), [Clearbit](#clearbit) |
| **OpenCorporates** | [`open_corporates.ex`](lib/prismatic_osint_sources/adapters/global/open_corporates.ex) | Key | Global company data | [Beneficial Ownership](#beneficial-ownership), [Crunchbase](#crunchbase) |
| **SpyOnWeb** | [`spyonweb.ex`](lib/prismatic_osint_sources/adapters/global/spyonweb.ex) | Key | Website relationships | [BuiltWith](#builtwith), [PublicWWW](#publicwww) |
| **PublicWWW** | [`publicwww.ex`](lib/prismatic_osint_sources/adapters/global/publicwww.ex) | Key | Source code search | [BuiltWith](#builtwith), [SpyOnWeb](#spyonweb) |
| **ZoomInfo** | [`zoominfo.ex`](lib/prismatic_osint_sources/adapters/global/zoominfo.ex) | Key | B2B contact intel | [LinkedIn Sales Navigator](#linkedin-sales-navigator), [Clearbit](#clearbit) |

### Geo/Certificate/Archive Intelligence (8)

| Adapter | Module | API | Description | Cross-Reference |
|---------|--------|-----|-------------|-----------------|
| **Common Crawl** | [`common_crawl.ex`](lib/prismatic_osint_sources/adapters/global/common_crawl.ex) | Free | Web archive | [Wayback Machine](#wayback-machine) |
| **Google Safe Browsing** | [`google_safebrowsing.ex`](lib/prismatic_osint_sources/adapters/global/google_safebrowsing.ex) | Key | URL safety | [PhishTank](#phishtank), [URLScan](#urlscan) |
| **SSLMate** | [`sslmate.ex`](lib/prismatic_osint_sources/adapters/global/sslmate.ex) | Key | Cert Transparency | [crt.sh](#crtsh) |
| **Wayback Machine** | [`wayback_machine.ex`](lib/prismatic_osint_sources/adapters/global/wayback_machine.ex) | Free | Internet Archive | [Common Crawl](#common-crawl) |

### Phone/Image/Search Intelligence (13)

| Adapter | Module | API | Description | Cross-Reference |
|---------|--------|-----|-------------|-----------------|
| **Bing Visual Search** | [`bing_visual_search.ex`](lib/prismatic_osint_sources/adapters/global/bing_visual_search.ex) | Key | Image recognition | [Google Vision](#google-vision), [TinEye](#tineye) |
| **DuckDuckGo** | [`duckduckgo.ex`](lib/prismatic_osint_sources/adapters/global/duckduckgo.ex) | Free | Privacy search | [Google Custom Search](#google-custom-search) |
| **ExifTool** | [`exif_tool.ex`](lib/prismatic_osint_sources/adapters/global/exif_tool.ex) | Local | EXIF extraction | [Google Vision](#google-vision) |
| **GDELT** | [`gdelt.ex`](lib/prismatic_osint_sources/adapters/global/gdelt.ex) | Free | Global events | [NewsAPI](#newsapi) |
| **Google Custom Search** | [`google_custom_search.ex`](lib/prismatic_osint_sources/adapters/global/google_custom_search.ex) | Key | Web search | [DuckDuckGo](#duckduckgo) |
| **Google Vision** | [`google_vision.ex`](lib/prismatic_osint_sources/adapters/global/google_vision.ex) | Key | Image analysis | [Bing Visual Search](#bing-visual-search), [TinEye](#tineye) |
| **NewsAPI** | [`newsapi.ex`](lib/prismatic_osint_sources/adapters/global/newsapi.ex) | Key | News aggregation | [GDELT](#gdelt) |
| **Numverify** | [`numverify.ex`](lib/prismatic_osint_sources/adapters/global/numverify.ex) | Key | Phone validation | [Twilio Lookup](#twilio-lookup), [Phone Reputation](#phone-reputation) |
| **Phone Reputation** | [`phone_reputation.ex`](lib/prismatic_osint_sources/adapters/global/phone_reputation.ex) | Free | Phone risk | [Numverify](#numverify), [Twilio Lookup](#twilio-lookup) |
| **TinEye** | [`tineye.ex`](lib/prismatic_osint_sources/adapters/global/tineye.ex) | Key | Reverse image | [Google Vision](#google-vision), [Bing Visual Search](#bing-visual-search) |
| **Twilio Lookup** | [`twilio_lookup.ex`](lib/prismatic_osint_sources/adapters/global/twilio_lookup.ex) | Key | Phone carrier | [Numverify](#numverify), [Phone Reputation](#phone-reputation) |

---

## EU Adapters (1)

| Adapter | Module | Source | Description | Cross-Reference |
|---------|--------|--------|-------------|-----------------|
| **EBR** | [`ebr.ex`](lib/prismatic_osint_sources/adapters/eu/ebr.ex) | ebr.org | European Business Register | [OpenCorporates](#opencorporates) |

---

## Sanctions Adapters (3)

| Adapter | Module | Source | Description | Cross-Reference |
|---------|--------|--------|-------------|-----------------|
| **EU Sanctions** | [`eu_sanctions.ex`](lib/prismatic_osint_sources/adapters/sanctions/eu_sanctions.ex) | ec.europa.eu | EU consolidated list | [OFAC SDN](#ofac-sdn), [UN Sanctions](#un-sanctions) |
| **OFAC SDN** | [`ofac_sdn.ex`](lib/prismatic_osint_sources/adapters/sanctions/ofac_sdn.ex) | treasury.gov | US sanctions list | [EU Sanctions](#eu-sanctions), [UN Sanctions](#un-sanctions) |
| **UN Sanctions** | [`un_sanctions.ex`](lib/prismatic_osint_sources/adapters/sanctions/un_sanctions.ex) | un.org | UN Security Council | [OFAC SDN](#ofac-sdn), [EU Sanctions](#eu-sanctions) |

---

## UK Adapters (1)

| Adapter | Module | Source | Description | Cross-Reference |
|---------|--------|--------|-------------|-----------------|
| **Companies House** | [`companies_house.ex`](lib/prismatic_osint_sources/adapters/uk/companies_house.ex) | gov.uk | UK company data | [Beneficial Ownership](#beneficial-ownership), [OpenCorporates](#opencorporates) |

---

## US Adapters (1)

| Adapter | Module | Source | Description | Cross-Reference |
|---------|--------|--------|-------------|-----------------|
| **SEC EDGAR** | [`sec_edgar.ex`](lib/prismatic_osint_sources/adapters/us/sec_edgar.ex) | sec.gov | SEC filings | [OpenCorporates](#opencorporates), [Crunchbase](#crunchbase) |

---

## Universal Adapters (2)

| Adapter | Module | Description | Cross-Reference |
|---------|--------|-------------|-----------------|
| **Email Intelligence** | [`email_intelligence.ex`](lib/prismatic_osint_sources/adapters/universal/email_intelligence.ex) | Multi-source email OSINT | [HIBP](#hibp), [Hunter](#hunter), [EmailRep](#emailrep) |
| **Email Intelligence (Rate Limited)** | [`email_intelligence_rate_limited.ex`](lib/prismatic_osint_sources/adapters/universal/email_intelligence_rate_limited.ex) | Rate-limited variant | [Email Intelligence](#email-intelligence) |

---

## Orchestrator

The [`orchestrator.ex`](lib/prismatic_osint_sources/orchestrator.ex) provides unified coordination:

```elixir
# Run single provider
{:ok, findings} = Orchestrator.run(:shodan, "8.8.8.8")

# Run multiple providers in parallel
{:ok, all_findings} = Orchestrator.run_all("example.com", [:shodan, :censys, :securitytrails])

# Auto-select providers based on subject type
{:ok, findings} = Orchestrator.auto_run("test@example.com")
```text

---

## Architecture

### Provider Behaviour

All adapters implement `PrismaticOsintCore.Behaviours.Provider`:

```elixir
@callback name() :: atom()
@callback init(keyword()) :: {:ok, state()} | {:error, term()}
@callback run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
```text

### Finding Schema

```elixir
Finding.new(
  title: "Shodan: 8.8.8.8 - 3 open ports",
  snippet: "Ports: 53 (DNS), 443 (HTTPS)...",
  category: :technical,
  risk_level: :medium,      # :low | :medium | :high | :critical
  confidence: 0.95,         # 0.0 - 1.0
  source_type: :tech_analysis,
  source_ref: "https://shodan.io/host/8.8.8.8",
  metadata: %{provider: "shodan", ip: "8.8.8.8", ports: [53, 443]}
)
```text

### Telemetry

All adapters emit telemetry:

```elixir
:telemetry.execute(
  [:prismatic, :osint, :provider, :run],
  %{duration: duration_ns},
  %{provider: :shodan, result: :success, findings_count: 3}
)
```text

---

## Quick Start

### Basic Usage

```elixir
alias PrismaticOsintSources.Adapters.Global.Shodan

{:ok, state} = Shodan.init(api_key: System.get_env("SHODAN_API_KEY"))
{:ok, findings} = Shodan.run("8.8.8.8", state)

Enum.each(findings, fn finding ->
  IO.puts("#{finding.title} - Risk: #{finding.risk_level}")
end)
```text

### Environment Variables

```bash
# Core Keys
export SHODAN_API_KEY="your-key"
export VIRUSTOTAL_API_KEY="your-key"
export CENSYS_API_ID="your-id"
export CENSYS_API_SECRET="your-secret"
export HIBP_API_KEY="your-key"
export HUNTER_API_KEY="your-key"

# Sanctions screening
# The EC endpoint is not anonymously readable (HTTP 403 without a token).
# Unset, the EU adapter returns :missing_credentials, callers mark the screen
# INCOMPLETE, and the decision pipeline refutes :proceed — it does not report
# an unscreened party as clean. OFAC and UN need no credentials.
export EU_SANCTIONS_TOKEN="***REMOVED***"

# See individual adapter documentation for all required keys
```text

---


---

## 5. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

## Testing

```bash
# Unit tests
mix test

# Property tests
mix test test/property_tests_test.exs

# Integration tests (requires API keys)
MIX_ENV=test LIVE_API_TESTS=true mix test test/integration/

# Benchmarks
mix run test/benchmarks/adapters_benchmark.exs
```

---

## Contributing

1. Implement `PrismaticOsintCore.Behaviours.Provider`
2. Add comprehensive `@moduledoc`
3. Include telemetry instrumentation
4. Write unit and property tests
5. Update this README with cross-references

---

## License

Proprietary - Prismatic Platform

---

## AIAD Integration

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **osint-intelligence-operative** | OSINT investigation coordination | Domain Expertise |
| **asset-intelligence-commander** | Asset intelligence operations | Domain Expertise |
| **network-intelligence-commander** | Network intelligence analysis | Domain Expertise |
| **fofr-commando** | Czech registry operations | Domain Expertise |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/investigate` | Comprehensive investigation |
| `/email-osint` | Email intelligence operations |
| `/google-hacking` | Google dorking searches |
| `/ghost-recon` | Stealth OSINT reconnaissance |
| `/delta-force` | Precision OSINT operations |

### Doctrine Compliance

This module operates under **NO MERCY, NO DOUBTS** doctrine:
- All adapters implement complete Provider behaviour
- Zero stubs or mocks - production code only
- Comprehensive telemetry and rate limiting

---

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[OSINT Core](../prismatic_osint_core/README.md)** - Core behaviours and schemas
- **[Czech Legal Domain](../prismatic_osint_czech_legal/README.md)** - Czech legal sources
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

**Built for intelligence at scale. 120 adapters. 7 categories. Zero compromises.**

*Part of [Prismatic Platform](../../README.md) - OSINT Sources Layer*
*Last Updated: 2026-01-21*
*Quality Score: 100/100*
*Total Adapters: 120*

---
---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_blackboard`](../prismatic_blackboard/README.md)
- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_safety`](../prismatic_safety/README.md)
- [`prismatic_storage_kuzudb`](../prismatic_storage_kuzudb/README.md)
- [`prismatic_storage_meilisearch`](../prismatic_storage_meilisearch/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_czech_autocrawler`](../prismatic_czech_autocrawler/README.md)
- [`prismatic_dd`](../prismatic_dd/README.md)
- [`prismatic_detection_engine`](../prismatic_detection_engine/README.md)
- [`prismatic_osint_business_financial`](../prismatic_osint_business_financial/README.md)
- [`prismatic_osint_czech_legal`](../prismatic_osint_czech_legal/README.md)
- [`prismatic_osint_eu_institutions`](../prismatic_osint_eu_institutions/README.md)
- [`prismatic_osint_network`](../prismatic_osint_network/README.md)
- [`prismatic_osint_social_media`](../prismatic_osint_social_media/README.md)
- [`prismatic_perimeter`](../prismatic_perimeter/README.md)
- [`prismatic_perimeter_web`](../prismatic_perimeter_web/README.md)
- [`prismatic_web`](../prismatic_web/README.md)

### Sibling Apps — OSINT Ecosystem

- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_czech_autocrawler`](../prismatic_czech_autocrawler/README.md)
- [`prismatic_czech_courts`](../prismatic_czech_courts/README.md)
- [`prismatic_osint_business_financial`](../prismatic_osint_business_financial/README.md)
- [`prismatic_osint_czech_legal`](../prismatic_osint_czech_legal/README.md)
- [`prismatic_osint_eu_institutions`](../prismatic_osint_eu_institutions/README.md)
- [`prismatic_osint_network`](../prismatic_osint_network/README.md)
- [`prismatic_osint_social_media`](../prismatic_osint_social_media/README.md)
- `prismatic_osint_sources` _(this app)_


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `EmailProcessor`
- `HtmlEntities`
- `Mix.Tasks.Benchmark.Osint`
- `Mix.Tasks.Linkedin.Login`
- `Mix.Tasks.Test.Adapters`
- `Mix.Tasks.Test.Adapters.All`
- `Mix.Tasks.Test.Adapters.Category`
- `Mix.Tasks.Test.Adapters.Credentials`
- `Mix.Tasks.Test.Adapters.Integration`
- `Mix.Tasks.Test.Adapters.Single`
- `PrismaticOsintSources`
- `PrismaticOsintSources.Adapters.Czech.Ares`
- `PrismaticOsintSources.Adapters.Czech.AresTesla`
- `PrismaticOsintSources.Adapters.Czech.Cedr`
- `PrismaticOsintSources.Adapters.Czech.Cnb`
- `PrismaticOsintSources.Adapters.Czech.CommercialRegister`
- `PrismaticOsintSources.Adapters.Czech.CommercialRegisterFallback`
- `PrismaticOsintSources.Adapters.Czech.CourtCases`
- `PrismaticOsintSources.Adapters.Czech.Ctu`
- `PrismaticOsintSources.Adapters.Czech.Cuzk`
- `PrismaticOsintSources.Adapters.Czech.DatoveSchranky`
- `PrismaticOsintSources.Adapters.Czech.Dph`
- `PrismaticOsintSources.Adapters.Czech.Eru`
- `PrismaticOsintSources.Adapters.Czech.Executors`
- `PrismaticOsintSources.Adapters.Czech.ForbesCz`
- `PrismaticOsintSources.Adapters.Czech.HlidacStatu`
- `PrismaticOsintSources.Adapters.Czech.InfoDeska`
- `PrismaticOsintSources.Adapters.Czech.Isir`
- `PrismaticOsintSources.Adapters.Czech.Isvs`
- `PrismaticOsintSources.Adapters.Czech.Justice`
- `PrismaticOsintSources.Adapters.Czech.LocalGovernment`
- `PrismaticOsintSources.Adapters.Czech.MLIntelligence`
- `PrismaticOsintSources.Adapters.Czech.NespolehlivyPlatce`
- `PrismaticOsintSources.Adapters.Czech.OrRegistry`
- `PrismaticOsintSources.Adapters.Czech.Parliament`
- `PrismaticOsintSources.Adapters.Czech.Podnikatel`
- `PrismaticOsintSources.Adapters.Czech.RegistrSmluv`
- `PrismaticOsintSources.Adapters.Czech.RejstrikFirem`
- `PrismaticOsintSources.Adapters.Czech.Res`
- `PrismaticOsintSources.Adapters.Czech.Rzp`
- `PrismaticOsintSources.Adapters.Czech.Senate`
- `PrismaticOsintSources.Adapters.Czech.SmartRouter`
- `PrismaticOsintSources.Adapters.Czech.Sukl`
- `PrismaticOsintSources.Adapters.Czech.Szif`
- `PrismaticOsintSources.Adapters.Czech.Uohs`
- `PrismaticOsintSources.Adapters.Czech.VerejneZakazky`
- `PrismaticOsintSources.Adapters.EU.EBR`
- `PrismaticOsintSources.Adapters.Global.AbuseIPDB`
- `PrismaticOsintSources.Adapters.Global.Ahmia`
- `PrismaticOsintSources.Adapters.Global.AlienVaultOTX`
- `PrismaticOsintSources.Adapters.Global.BGPView`
- `PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry`
- `PrismaticOsintSources.Adapters.Global.BinaryEdge`
- `PrismaticOsintSources.Adapters.Global.BingVisualSearch`
- `PrismaticOsintSources.Adapters.Global.BitcoinAbuse`
- `PrismaticOsintSources.Adapters.Global.BlockchainCom`
- `PrismaticOsintSources.Adapters.Global.BuiltWith`
- `PrismaticOsintSources.Adapters.Global.Censys`
- `PrismaticOsintSources.Adapters.Global.Chainalysis`
- `PrismaticOsintSources.Adapters.Global.Clearbit`
- `PrismaticOsintSources.Adapters.Global.CoinGecko`
- `PrismaticOsintSources.Adapters.Global.CoinMarketCap`
- `PrismaticOsintSources.Adapters.Global.CommonCrawl`
- `PrismaticOsintSources.Adapters.Global.CourtRecords`
- `PrismaticOsintSources.Adapters.Global.CrtSh`
- `PrismaticOsintSources.Adapters.Global.Crunchbase`
- `PrismaticOsintSources.Adapters.Global.CrystalBlockchain`
- `PrismaticOsintSources.Adapters.Global.DNSDumpster`
- `PrismaticOsintSources.Adapters.Global.Dehashed`
- `PrismaticOsintSources.Adapters.Global.DomainBigData`
- `PrismaticOsintSources.Adapters.Global.DuckDuckGo`
- `PrismaticOsintSources.Adapters.Global.Elliptic`
- `PrismaticOsintSources.Adapters.Global.EmailRep`
- `PrismaticOsintSources.Adapters.Global.Etherscan`
- `PrismaticOsintSources.Adapters.Global.ExifTool`
- `PrismaticOsintSources.Adapters.Global.ExploitDB`
- `PrismaticOsintSources.Adapters.Global.FullContact`
- `PrismaticOsintSources.Adapters.Global.GDELT`
- `PrismaticOsintSources.Adapters.Global.GitHubCode`
- `PrismaticOsintSources.Adapters.Global.GitLabCode`
- `PrismaticOsintSources.Adapters.Global.GoogleCustomSearch`
- `PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing`
- `PrismaticOsintSources.Adapters.Global.GoogleVision`
- `PrismaticOsintSources.Adapters.Global.GreyNoise`
- `PrismaticOsintSources.Adapters.Global.HIBP`
- `PrismaticOsintSources.Adapters.Global.Hunter`
- `PrismaticOsintSources.Adapters.Global.IP2Location`
- `PrismaticOsintSources.Adapters.Global.IPData`
- `PrismaticOsintSources.Adapters.Global.IPQualityScore`
- `PrismaticOsintSources.Adapters.Global.IPStack`
- `PrismaticOsintSources.Adapters.Global.IPinfo`
- `PrismaticOsintSources.Adapters.Global.IntelligenceX`
- `PrismaticOsintSources.Adapters.Global.LinkedIn.ProfileExtractor`
- `PrismaticOsintSources.Adapters.Global.LinkedInAuthenticated`
- `PrismaticOsintSources.Adapters.Global.LinkedInSalesNavigator`
- `PrismaticOsintSources.Adapters.Global.MalwareBazaar`
- `PrismaticOsintSources.Adapters.Global.MaxMind`
- `PrismaticOsintSources.Adapters.Global.NPMRegistry`
- `PrismaticOsintSources.Adapters.Global.NVD`
- `PrismaticOsintSources.Adapters.Global.NewsAPI`
- `PrismaticOsintSources.Adapters.Global.Numverify`
- `PrismaticOsintSources.Adapters.Global.Onyphe`
- `PrismaticOsintSources.Adapters.Global.OpenCorporates`
- `PrismaticOsintSources.Adapters.Global.OpenSanctions`
- `PrismaticOsintSources.Adapters.Global.PassiveTotal`
- `PrismaticOsintSources.Adapters.Global.PhishTank`
- `PrismaticOsintSources.Adapters.Global.PhoneReputation`
- `PrismaticOsintSources.Adapters.Global.Pipl`
- `PrismaticOsintSources.Adapters.Global.PublicWWW`
- `PrismaticOsintSources.Adapters.Global.Pulsedive`
- `PrismaticOsintSources.Adapters.Global.PyPI`
- `PrismaticOsintSources.Adapters.Global.RIPEStat`
- `PrismaticOsintSources.Adapters.Global.Robtex`
- `PrismaticOsintSources.Adapters.Global.SSLMate`
- `PrismaticOsintSources.Adapters.Global.SecurityTrails`
- `PrismaticOsintSources.Adapters.Global.Shodan`
- `PrismaticOsintSources.Adapters.Global.Snyk`
- `PrismaticOsintSources.Adapters.Global.SocialSearcher`
- `PrismaticOsintSources.Adapters.Global.Spamhaus`
- `PrismaticOsintSources.Adapters.Global.SpyOnWeb`
- `PrismaticOsintSources.Adapters.Global.TeamCymru`
- `PrismaticOsintSources.Adapters.Global.ThreatCrowd`
- `PrismaticOsintSources.Adapters.Global.ThreatFox`
- `PrismaticOsintSources.Adapters.Global.TinEye`
- `PrismaticOsintSources.Adapters.Global.TwilioLookup`
- `PrismaticOsintSources.Adapters.Global.URLScan`
- `PrismaticOsintSources.Adapters.Global.URLhaus`
- `PrismaticOsintSources.Adapters.Global.ViewDNS`
- `PrismaticOsintSources.Adapters.Global.VirusTotal`
- `PrismaticOsintSources.Adapters.Global.WalletExplorer`
- `PrismaticOsintSources.Adapters.Global.WaybackMachine`
- `PrismaticOsintSources.Adapters.Global.Whoisology`
- `PrismaticOsintSources.Adapters.Global.ZoomEye`
- `PrismaticOsintSources.Adapters.Global.ZoomInfo`
- `PrismaticOsintSources.Adapters.Sanctions.EUSanctions`
- `PrismaticOsintSources.Adapters.Sanctions.OfacSdn`
- `PrismaticOsintSources.Adapters.Sanctions.UNSanctions`
- `PrismaticOsintSources.Adapters.UK.CompaniesHouse`
- `PrismaticOsintSources.Adapters.US.SecEdgar`
- `PrismaticOsintSources.Adapters.Universal.EmailIntelligence`
- `PrismaticOsintSources.Adapters.Universal.EmailIntelligenceRateLimited`
- `PrismaticOsintSources.Application`
- `PrismaticOsintSources.Benchmark.AdapterBenchmarks`
- `PrismaticOsintSources.Benchmark.BreachIntelligence`
- `PrismaticOsintSources.Benchmark.Core`
- `PrismaticOsintSources.Benchmark.CryptoIntelligence`
- `PrismaticOsintSources.Benchmark.CzechIntelligence`
- `PrismaticOsintSources.Benchmark.DomainIntelligence`
- `PrismaticOsintSources.Benchmark.EmailIntelligence`
- `PrismaticOsintSources.Benchmark.IpIntelligence`
- `PrismaticOsintSources.Benchmark.ReportGenerator`
- `PrismaticOsintSources.Benchmark.Runner`
- `PrismaticOsintSources.Benchmark.SocialIntelligence`
- `PrismaticOsintSources.Benchmark.ThreatIntelligence`
- `PrismaticOsintSources.Domains.CzechLegal`
- `PrismaticOsintSources.Domains.Sanctions`
- `PrismaticOsintSources.Enrichment`
- `PrismaticOsintSources.Features.EntityExtractor`
- `PrismaticOsintSources.HTTPClient`
- `PrismaticOsintSources.Integration.BlackboardPublisher`
- `PrismaticOsintSources.Mycelial.CzechLegalCoordinator`
- `PrismaticOsintSources.Mycelial.CzechParsingUtils`
- `PrismaticOsintSources.Orchestrator`
- `PrismaticOsintSources.Pipeline.OsintBroadway`
- `PrismaticOsintSources.Pipelines.CzechBusinessIntelligence`
- `PrismaticOsintSources.Storage`
- `PrismaticOsintSources.Telemetry.ORAdapterTelemetry`
- `PrismaticOsintSources.Validation`
- `RetryMiddleware`
- `SimpleRateLimiter`
<!-- /RDME:MODULE-INDEX -->
