+++
title = "Automating M&A Due Diligence with Intelligence Technology"
date = 2026-03-21
description = "How Prismatic's DD module accelerates M&A due diligence: automated entity analysis, cross-registry verification, relationship mapping, and risk scoring for Czech and EU transactions."

[extra]
author = "Tomas Korcak (korczis)"
category = "deep-dive"
tags = ["due-diligence", "ma", "automation", "intelligence", "czech", "compliance"]
reading_time = "12 min"
keywords = ["M&A due diligence automation", "automated due diligence", "Czech DD process", "entity verification", "risk scoring", "transaction intelligence"]
image = "/images/blog/ma-due-diligence.png"
word_count = 2100
date_created = "2026-03-21"
date_modified = "2026-03-21"
quality_score = 88
see_also = ["due-diligence", "osint", "entity-resolution", "knowledge-graph", "kyc"]
image_alt = "Automating M&A Due Diligence with Intelligence Technology - Prismatic Platform"

[taxonomies]
tags = ["due-diligence", "ma", "automation", "intelligence", "czech", "compliance"]
categories = ["deep-dive"]
+++
Due diligence in M&A transactions is traditionally a manual, expensive, and time-consuming process. Analysts review thousands of documents, verify entity details across multiple registries, and piece together ownership structures by hand. Prismatic's DD module automates the intelligence-gathering phase, reducing weeks of manual work to hours of automated analysis.

## The Due Diligence Challenge

A typical Czech M&A transaction requires verification against:

- **Business registries** -- ARES, Justice.cz, Trade Register
- **Financial data** -- annual reports, credit ratings, outstanding debts
- **Legal records** -- court cases, insolvency proceedings, enforcement actions
- **Beneficial ownership** -- UBO registers, shareholder chains
- **Sanctions** -- EU, US OFAC, UK HMT, Czech national lists
- **Real estate** -- property ownership, liens, encumbrances
- **Tax compliance** -- VAT registration, tax debts

For a target company with 10 related entities, this means hundreds of individual lookups across dozens of sources.

## The DD Pipeline

Prismatic's DD pipeline operates in two phases:

### Phase 1: Client (Data Collection)

The Client phase fetches data from all relevant sources concurrently:

```elixir
defmodule PrismaticDD.Pipeline.Client do
  def fetch_all(entity, source_groups) do
    tasks = Enum.map(source_groups, fn group ->
      Task.async(fn ->
        adapters = PrismaticOsintCore.adapters_for_group(group)
        results = Enum.map(adapters, fn adapter ->
          adapter.search(entity.query, entity.params)
        end)
        {group, results}
      end)
    end)

    Task.await_many(tasks, timeout: 30_000)
  end
end
```

Source groups include: Czech registries, EU sources, global databases, sanctions lists, financial data, and web intelligence. The Client phase runs all groups in parallel.

### Phase 2: Loader (Analysis)

The Loader phase processes raw results into structured intelligence:

1. **Entity resolution** -- match and merge records across sources
2. **Relationship extraction** -- identify directors, shareholders, addresses
3. **Risk scoring** -- flag sanctions matches, insolvency, litigation
4. **Confidence scoring** -- apply Nabla framework to all findings
5. **Report generation** -- compile findings into a structured DD report

## Case Management

DD investigations are organized as cases:

```elixir
# Create a new DD case
{:ok, case} = PrismaticDD.create_case(%{
  title: "Acquisition of Target s.r.o.",
  type: :comprehensive,
  entities: [
    %{name: "Target s.r.o.", ico: "12345678", type: :company},
    %{name: "Jan Novak", type: :person, role: :director}
  ]
})

# Run the pipeline
{:ok, results} = PrismaticDD.run_pipeline(case.id)
```

Cases track status, assigned analysts, findings, and timeline. The LiveView interface at `/hub/dd/cases` provides a dashboard for managing active investigations.

## Entity Analysis

For each entity in a DD case, the pipeline produces a comprehensive profile:

**Company Profile**:
- Registration details (name, ICO, address, legal form, founding date)
- Current officers (directors, board members, proxies)
- Shareholder structure (including intermediate holdings)
- Financial summary (revenue, profit, assets, liabilities)
- Legal status (active, in liquidation, insolvent)
- Compliance flags (sanctions, PEP exposure, adverse media)

**Person Profile**:
- Identity verification across official registries
- Directorship history (current and historical)
- Sanctions screening
- PEP (Politically Exposed Person) assessment
- Related entities (companies, addresses)

## Relationship Mapping

The graph database (KuzuDB) captures relationships between entities:

<div id="ma-dd-ownership-vis" style="height:380px;border:1px solid rgba(255,255,255,0.08);background:#000;border-radius:6px;margin:1.5rem 0;position:relative">
  <noscript><pre>[Target s.r.o.] ──owned_by(70%)──► [Holding a.s.]
       │                                  │
       ├──director──► [Jan Novak]         ├──director──► [Jan Novak]
       │                                  │
       └──address──► [Praha 1]            └──owned_by──► [Offshore Ltd.]
                                                              │
                                                              └──jurisdiction──► [Cyprus]</pre></noscript>
</div>
<script src="https://cdn.jsdelivr.net/npm/vis-network@9.1.9/dist/vis-network.min.js" defer></script>
<script>
(function(){
  function init(){
    var el = document.getElementById('ma-dd-ownership-vis');
    if (!el || !window.vis) { setTimeout(init, 200); return; }
    var nodes = new vis.DataSet([
      {id:'target',label:'Target s.r.o.',color:{background:'#dc2626',border:'#ffffff'},font:{color:'#fff'},shape:'box'},
      {id:'holding',label:'Holding a.s.',color:{background:'#1f2937',border:'#ffffff'},font:{color:'#fff'},shape:'box'},
      {id:'novak',label:'Jan Novak',color:{background:'#374151',border:'#9ca3af'},font:{color:'#fff'},shape:'ellipse'},
      {id:'praha',label:'Praha 1',color:{background:'#1f2937',border:'#9ca3af'},font:{color:'#9ca3af'},shape:'diamond'},
      {id:'offshore',label:'Offshore Ltd.',color:{background:'#7f1d1d',border:'#dc2626'},font:{color:'#fff'},shape:'box'},
      {id:'cyprus',label:'Cyprus',color:{background:'#1f2937',border:'#9ca3af'},font:{color:'#9ca3af'},shape:'diamond'}
    ]);
    var edges = new vis.DataSet([
      {from:'holding',to:'target',label:'owns 70%',arrows:'to',color:{color:'#dc2626'},font:{color:'#dc2626',size:10,strokeWidth:0,background:'#000'}},
      {from:'target',to:'novak',label:'director',arrows:'to',color:{color:'#9ca3af'},font:{color:'#9ca3af',size:10,strokeWidth:0,background:'#000'}},
      {from:'holding',to:'novak',label:'director',arrows:'to',color:{color:'#9ca3af'},font:{color:'#9ca3af',size:10,strokeWidth:0,background:'#000'}},
      {from:'target',to:'praha',label:'address',arrows:'to',color:{color:'#9ca3af'},font:{color:'#9ca3af',size:10,strokeWidth:0,background:'#000'}},
      {from:'offshore',to:'holding',label:'owns',arrows:'to',color:{color:'#dc2626'},font:{color:'#dc2626',size:10,strokeWidth:0,background:'#000'}},
      {from:'offshore',to:'cyprus',label:'jurisdiction',arrows:'to',color:{color:'#9ca3af'},font:{color:'#9ca3af',size:10,strokeWidth:0,background:'#000'}}
    ]);
    new vis.Network(el, {nodes:nodes,edges:edges}, {
      physics:{stabilization:{iterations:300},barnesHut:{gravitationalConstant:-3500,springLength:170,centralGravity:0.1}},
      interaction:{hover:true,zoomView:true,dragView:true},
      edges:{smooth:{type:'curvedCW',roundness:0.18}}
    });
  }
  if (document.readyState === 'complete') init();
  else window.addEventListener('load', init);
})();
</script>

This reveals the complete ownership chain: Target is majority-owned by a Czech holding company, which is owned by a Cypriot entity. The same director appears in both Czech entities -- a common pattern that is not inherently problematic but warrants investigation.

## Risk Scoring

The Decision Engine assigns risk scores based on weighted factors:

| Factor | Weight | Red Flags |
|--------|--------|-----------|
| Sanctions exposure | 0.25 | Direct match, or director/shareholder match |
| Insolvency history | 0.20 | Active proceedings, historical bankruptcies |
| Ownership complexity | 0.15 | Offshore structures, circular ownership |
| Financial health | 0.15 | Negative equity, declining revenue |
| Litigation | 0.10 | Active court cases, enforcement actions |
| Compliance gaps | 0.10 | Missing filings, lapsed licenses |
| PEP exposure | 0.05 | Directors or shareholders who are PEPs |

Scores translate to risk levels: Low (0-30), Medium (31-60), High (61-80), Critical (81-100).

## Seller-Side Dataroom

For sell-side transactions, Prismatic provides a dataroom module:

- **36-item checklist** (CZ/EN bilingual) covering corporate, financial, legal, tax, HR, and IP documents
- **Document management** with approval workflows
- **Role-based access control** (deal lead, analyst, reviewer, external counsel)
- **Audit trail** for all document access and status changes

The dataroom ensures completeness and provides a professional interface for buyer review.

## Contradiction Detection

One of the most valuable features of automated DD is contradiction detection:

- ARES reports 3 employees, but the annual report lists 50
- The registered address does not match the website's contact page
- A director listed as active in Justice.cz is listed as deceased in another source
- Revenue reported to the tax authority differs from the figure in the annual report

These contradictions are flagged automatically and ranked by severity. In manual DD, such discrepancies often go unnoticed across thousands of pages of documents.

## Real-World Application

In a recent DD engagement analyzing a Czech holding structure, the platform:

- Processed 3 ZIP archives of source documents
- Identified 17 entities across multiple jurisdictions
- Found 7 critical contradictions (including a 571M CZK valuation discrepancy)
- Mapped 30+ cross-entity relationships
- Generated a comprehensive HTML report with source links

The entire analysis completed in hours rather than the weeks required for manual review.

## Conclusion

Automated DD does not replace human judgment. It replaces human data gathering. By automating the collection, verification, and correlation of intelligence across hundreds of sources, analysts can focus on what they do best: interpreting findings and making recommendations.

---

*Explore the {{ cross_link(path="/hub/dd/cases", text="DD Dashboard") }} or learn about the [Decision Engine](@/blog/decision-engine-data-to-intelligence.md) for scoring methodology.*
