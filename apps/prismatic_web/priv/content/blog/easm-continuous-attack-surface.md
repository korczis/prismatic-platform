+++
title = "EASM as a Closed Loop: Discovery, Rating, Remediation, Repeat"
date = 2026-04-09
description = "External Attack Surface Management only works as a closed loop. How Prismatic Perimeter discovers assets, rates them, feeds the decision engine, and shortens time-to-remediation from weeks to hours."

[extra]
author = "Tomáš Korcak (korczis)"
category = "security"
tags = ["easm", "perimeter", "security", "nis2", "closed-loop"]
reading_time = "8 min"
keywords = ["EASM closed loop", "attack surface management", "Prismatic Perimeter", "NIS2 compliance"]
image = "/images/blog/easm-loop.png"
featured = true
word_count = 540
date_created = "2026-04-09"
date_modified = "2026-04-09"
quality_score = 35
see_also = ["easm", "attack-surface", "nis2", "threat-intelligence", "risk-score"]
image_alt = "EASM Closed Loop: Discover, Rate, Remediate"

[taxonomies]
tags = ["easm", "perimeter", "security", "nis2", "closed-loop"]
categories = ["security"]
+++
A vulnerability scan is not security. A report is not security. Security is the closed loop between *discovering* what you own, *rating* what matters, *remediating* what's broken, and *proving* it stayed fixed. [EASM](@/glossary/easm.md) fails whenever any of those four edges break.

## The four edges

<div id="easm-cycle-canvas" style="height:380px;border:1px solid rgba(255,255,255,0.08);background:#000;border-radius:6px;margin:1.5rem 0;position:relative">
  <noscript><pre>           ┌─────────────┐
           │  Discover   │
           └──────┬──────┘
                  ▼
           ┌─────────────┐
           │    Rate     │
           └──────┬──────┘
                  ▼
           ┌─────────────┐
           │  Remediate  │
           └──────┬──────┘
                  ▼
           ┌─────────────┐
           │   Verify    │
           └──────┬──────┘
                  │
                  └──── (loop back to Discover)</pre></noscript>
</div>
<script src="https://cdn.jsdelivr.net/npm/p5@1.9.0/lib/p5.min.js" defer></script>
<script>
(function(){
  function start(){
    if (!window.p5) { setTimeout(start, 200); return; }
    var el = document.getElementById('easm-cycle-canvas');
    if (!el) return;
    new p5(function(p){
      var stages = [
        {label:'DISCOVER',  detail:'find what you own'},
        {label:'RATE',      detail:'score what matters'},
        {label:'REMEDIATE', detail:'fix what is broken'},
        {label:'VERIFY',    detail:'prove it stayed fixed'}
      ];
      var pulses = [];
      var w = 0, h = 0;
      p.setup = function(){
        w = el.clientWidth || 800; h = el.clientHeight || 380;
        var c = p.createCanvas(w, h);
        c.style('display','block');
        for (var i=0;i<6;i++) pulses.push({t:i/6,speed:0.0028,red:Math.random()<0.18});
      };
      p.windowResized = function(){
        w = el.clientWidth || 800; h = el.clientHeight || 380;
        p.resizeCanvas(w, h);
      };
      function pos(angle){
        var cx = w/2, cy = h/2;
        var r = Math.min(w, h) * 0.32;
        return {x: cx + r*Math.cos(angle), y: cy + r*Math.sin(angle)};
      }
      p.draw = function(){
        p.clear(); p.background(0,0);
        // ring
        p.noFill(); p.stroke(255,255,255,30); p.strokeWeight(1.5);
        p.ellipse(w/2, h/2, Math.min(w,h)*0.64);
        // stage nodes
        for (var i=0;i<4;i++){
          var a = -Math.PI/2 + (i/4)*Math.PI*2;
          var pp = pos(a);
          var isLast = (i===3);
          p.noStroke(); p.fill(isLast?220:255, isLast?38:255, isLast?38:255, 50);
          p.circle(pp.x, pp.y, 76);
          p.fill(isLast?220:255, isLast?38:255, isLast?38:255);
          p.circle(pp.x, pp.y, 16);
          p.fill(230); p.textFont('Inter, system-ui, sans-serif'); p.textAlign(p.CENTER); p.textSize(13); p.textStyle(p.BOLD);
          p.text(stages[i].label, pp.x, pp.y+38);
          p.fill(140); p.textSize(10); p.textStyle(p.NORMAL);
          p.text(stages[i].detail, pp.x, pp.y+52);
        }
        // pulses orbiting
        for (var k=pulses.length-1;k>=0;k--){
          var pu = pulses[k];
          pu.t = (pu.t + pu.speed) % 1;
          var ang = -Math.PI/2 + pu.t*Math.PI*2;
          var pp2 = pos(ang);
          p.noStroke();
          if (pu.red) p.fill(220,38,38,220); else p.fill(255,255,255,200);
          p.circle(pp2.x, pp2.y, 5 + 2*Math.sin(p.frameCount*0.1+k));
        }
        // hint
        p.noStroke(); p.fill(120); p.textSize(10); p.textAlign(p.CENTER);
        p.text('Continuous loop · break any edge and the loop dies', w/2, h-12);
      };
    }, el);
  }
  if (document.readyState === 'complete') start();
  else window.addEventListener('load', start);
})();
</script>

Most "EASM tools" are single-edge: they scan. They hand you a PDF. The remaining three edges are left to humans who then drift out of sync within a week.

## Discovery: assets you forgot you owned

Discovery starts from a seed (domain, ASN, company name) and fans out across [DNS](@/glossary/dns.md), certificate transparency, WHOIS, reverse-DNS, and passive-DNS sources. Each finding carries provenance so downstream stages know *how* it was discovered:

```elixir
%Asset{
  host: "forgotten-staging.example.com",
  source: :cert_transparency,
  first_seen: ~U[2026-04-09 03:14:00Z],
  tier: :t1,
  evidence: %{ct_log: "...", sha256: "..."}
}
```

The hard part is not finding new assets. The hard part is not forgetting old ones. Every asset discovered stays in the registry even after it disappears, because "gone" is a signal too.

## Rating: not every finding is equal

An expired cert on marketing.example.com is not the same problem as an open Redis on prod-db. Ratings combine exposure, criticality, and context:

- **Exposure** — can the internet reach it?
- **Criticality** — does a business process depend on it?
- **Context** — is the owning team on-call?

The [risk score](@/glossary/risk-score.md) is computed per finding and fed into the decision engine as a sealed envelope — so the operator dashboard can sort "what to fix first" in real time instead of arguing in a meeting.

## Remediation: tickets are a symptom

A ticket is an admission that the loop is broken. Prismatic Perimeter instead emits an *intent* — "this host should not expose port 6379" — and checks it on the next discovery pass. If the intent is satisfied, the finding closes automatically. If not, it reopens. No one manually updates status fields.

## Verification: the loop must close

Every closed finding is re-tested on a cadence appropriate to its tier. T1 findings get re-verified hourly. T4 findings get re-verified daily. A finding that silently reopens is a louder signal than a finding that never closed.

## NIS2 and why this matters now

Under [NIS2](@/glossary/nis2.md), Czech critical-infrastructure entities owe regulators a defensible answer to "what do you own, and how do you know?" A closed-loop EASM is that answer. An Excel sheet is not.

## Where to go next

- **Academy**: {{ cross_link(path="/academy/learn/easm-development", text="EASM Development") }} — build the loop end-to-end
- **Academy**: {{ cross_link(path="/academy/learn/color-team-security", text="Color Team Security") }} — red/blue/purple workflows
- **Glossary**: [EASM](@/glossary/easm.md), [Attack Surface](@/glossary/attack-surface.md), [NIS2](@/glossary/nis2.md), [Threat Intelligence](@/glossary/threat-intelligence.md), [Risk Score](@/glossary/risk-score.md)

Four edges. Close all of them or you do not have EASM — you have a scan.
