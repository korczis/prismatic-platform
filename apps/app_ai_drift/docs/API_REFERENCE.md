# AI Drift API Reference

## Endpoints

### POST /api/v1/events
Ingest HR decision events.

**Request:**
```json
{
  "tenant_id": "uuid",
  "decision_id": "uuid",
  "decision_type": "hiring|promotion|termination",
  "timestamp": "2024-01-30T10:00:00Z",
  "ai_confidence": 0.95,
  "ai_recommendation": "approve",
  "final_decision": "approve",
  "features": {}
}
```

### GET /api/v1/drift/{tenant_id}
Get current drift metrics.

### GET /api/v1/baselines/{tenant_id}
Retrieve baseline statistics.

### POST /api/v1/alerts/subscribe
Subscribe to drift alerts via webhook.

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
