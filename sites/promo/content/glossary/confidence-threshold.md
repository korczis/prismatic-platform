+++
title = "Confidence Threshold"
weight = 34
[extra]
description = "Tau values defining required confidence for decisions (0.95 critical to 0.50 research)"
category = "epistemic"
related_terms = ["nabla-infinity", "trinity-gate", "signal-plurality", "nm-nd"]
+++

## Definition

Confidence Thresholds are tau (t) values that define the minimum confidence required before taking action in different contexts. The platform defines four levels: 0.95 for critical decisions (security, production deployments), 0.80 for standard operations, 0.60 for exploratory analysis, and 0.50 for research queries. These thresholds govern the NABLA-to-NM/ND transition point.

## Context

Within the Prismatic Platform, confidence thresholds bridge epistemic investigation and decisive execution. During NABLA exploration, agents accumulate evidence and compute confidence scores. When confidence reaches the appropriate threshold AND Trinity Gate passes, the system transitions to NM/ND execution mode. Security Ratings use 0.95 thresholds given their critical nature. Agent coordination uses 0.80 for standard operations. The threshold system prevents both premature action and analysis paralysis.

## See Also

- [NABLA Infinity](/glossary/nabla-infinity/) - Framework defining threshold contexts
- [Trinity Gate](/glossary/trinity-gate/) - Gate that must pass alongside threshold
- [NM/ND Doctrine](/glossary/nm-nd/) - Execution mode entered above threshold
- [Intelligence Fusion](/glossary/intelligence-fusion/) - Confidence scoring methodology
