# Can Prismatic Update Investigations in Real-Time?

Prismatic maintains standing investigations that update automatically as new data arrives. This is essential for compliance monitoring (NIS2, CER) where risk profiles change when companies acquire new shareholders, suppliers change, or entities appear on new sanctions lists.

**Real-time data sources**:
- EU Sanctions List (updated 2x weekly)
- US OFAC List (continuous updates)
- Czech Business Register (daily batch updates)
- Supplier/customer disclosures (continuous from APIs)
- News feeds and public records (streaming)

**Prismatic's real-time update mechanism**:

1. **Subscription system**: When an investigation is marked for monitoring, Prismatic subscribes to relevant data source feeds.

2. **Incremental ingestion**: New data is ingested and merged into the KuzuDB graph without requiring a full re-ingestion cycle. If Czech Business Register reports a new shareholder for an existing company, Prismatic adds the new relationship and re-runs topology analysis.

3. **Delta analysis**: Prismatic compares new graph state to previous state. Changed relationships trigger re-analysis. "Company A acquired 25% stake in Company B" triggers: re-check if this creates control cycles, re-run beneficial owner analysis, re-check sanctions exposure through new paths.

4. **Alert generation**: If topology analysis reveals a new risk (e.g., sanctioned entity now owns >5% of watched company), Prismatic generates alert and notifies stakeholders.

5. **Confidence decay**: Data ages; confidence in old OSINT claims decreases over time unless refreshed. Prismatic automatically re-queries sources for stale data.

**Operational impact**: Critical infrastructure operators and compliance teams can set-and-forget monitoring. Prismatic continuously updates risk profiles, re-runs analysis, and alerts on material changes. No manual checking required.

**Example**: EU adds Entity X to sanctions list. Prismatic's compliance team investigating Company Y (customer of X) immediately sees: "New sanctions exposure detected: X acquired 30 minutes ago. Prismatic recommends contract review." Decision-makers get alerts within minutes, not days.

**Further reading**: [Compliance Automation](/docs/answers/16-compliance-automation.md) | [Live Cases](/cases/)