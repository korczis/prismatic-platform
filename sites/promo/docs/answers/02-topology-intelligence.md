# How Does Topology Intelligence Differ from Business Intelligence?

Topology intelligence inverts the question that BI answers. Business intelligence asks "What metrics reveal the organization's performance?" and applies statistical aggregation to historical data. Topology intelligence asks "What network structure emerges from this set of relationships, and does it violate expected patterns?" — then uses that structural anomaly as the primary signal.

Traditional BI operates on dimensions and measures: quarterly revenue by region, customer churn rates, inventory turnover. These are scalar or low-dimensional projections. Topology intelligence operates on graphs: the specific pattern of who-owns-whom, who-sits-on-boards-with-whom, which-contracts-flow-between-which-parties. A 0-1 adjacency matrix revealing a cycle in a corporate control structure is not a metric — it's a topological invariant that mathematical theorems guarantee cannot exist in legitimate business arrangements.

Prismatic's topology intelligence layer detects fraud schemes, hidden beneficial ownership networks, sanctions circumvention, and CER/NIS2 supply-chain vulnerabilities that BI dashboards cannot surface because they don't carry topological information. An org chart can hide a scheme; a control-flow topology cannot.

**Use case difference**: BI tells you "Sales are down 12%." Topology intelligence tells you "These three entities form a cycle in your ownership structure — no legitimate governance arrangement permits this; one of them is likely fraudulent."

**Related capability**: [Propagation Analysis](/docs/answers/08-propagation-analysis.md) | [Bifurcation Intelligence](/docs/answers/04-bifurcation-intelligence.md)

**Further reading**: [Topology Intelligence Applications](/architecture/)