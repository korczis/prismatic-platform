# Prismatic Influence (`prismatic_influence`) - Network Influence Analysis & Prediction Engine

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-development-orange.svg)]()
[![Domain](https://img.shields.io/badge/Domain-network%20science-blue.svg)]()

## Abstract

`prismatic_influence` is a core module within the Prismatic Platform, dedicated to the rigorous analysis, modeling, and prediction of influence dynamics within diverse complex systems, such as social networks, organizational structures, and multi-agent environments. It provides sophisticated capabilities for identifying key influencers, mapping propagation pathways, quantifying influence scores, and understanding how information, ideas, or behaviors diffuse through networks. This module is crucial for strategic intelligence, behavioral prediction, and optimizing communication and counter-influence strategies in dynamic human and AI-driven environments.

---

## 1. Theoretical Foundation

### 1.1 Problem Statement

Understanding and leveraging influence is fundamental to effective decision-making, strategic communication, and organizational dynamics. In complex networks, influence is often emergent, non-linear, and difficult to quantify or predict. `prismatic_influence` addresses these challenges by integrating principles from network science, social psychology, and distributed systems:

-   **Influence Maximization & Network Science:** This module is built upon the theoretical foundations of network science and influence maximization problems. It utilizes concepts such as various centrality measures (degree, betweenness, closeness, eigenvector centrality) to identify influential nodes within a graph. It also employs models of information/contagion diffusion (e.g., Independent Cascade Model, Linear Threshold Model) to predict how information or behaviors propagate through network structures.
-   **Social Psychology of Influence:** Draws from theories in social psychology concerning persuasion, conformity, opinion dynamics, and social learning. It operationalizes these psychological principles into computational models to analyze how individuals (or agents) are influenced by their network peers and how collective behaviors emerge.
-   **Behavioral Economics & Nudge Theory:** Where applicable, the module can incorporate insights from behavioral economics, particularly Nudge Theory, to understand how subtle interventions or framing effects can shape decisions within a network by leveraging inherent cognitive biases.
-   **Multi-Agent System (MAS) Coordination & Leadership:** Within the context of MAS, `prismatic_influence` analyzes how certain agents might exert disproportionate influence over collective decision-making, resource allocation, or the emergence of collective intelligence. This is crucial for designing effective coordination and leadership strategies in autonomous systems.
-   **Adversarial Influence & Counter-Influence:** Acknowledges the reality of malicious influence campaigns (e.g., misinformation, propaganda). By modeling influence dynamics, the module provides tools to analyze and predict the spread of adversarial narratives, aiding in the development of robust counter-influence strategies and resilience frameworks, linking to [Prismatic Evil](#prismatic_evil).

---

## 2. Architecture & Design

`prismatic_influence` functions as a central analytical engine for network influence, ingesting various forms of network data and outputting quantitative and qualitative insights into influence dynamics.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Network Data Inputs
        A[Social Network Graphs (e.g., from app_social_agents)] --> B{Influence Analysis Engine};
        C[Communication Logs (e.g., from prismatic_3nl)] --> B;
        D[Agent Interaction Logs (prismatic_agents)] --> B;
        E[Behavioral Telemetry (prismatic_core)] --> B;
    end

    subgraph "Prismatic Influence (prismatic_influence)"
        B -- Processes --> F[Network Analyzer];
        F -- Extracts --> G[Centrality Measures & Network Structure];
        G -- Feeds Into --> H[Influence Modeling Algorithms];
        H -- Quantifies --> I[Influence Scores (Node/Edge)];
        H -- Predicts --> J[Propagation Pathway Models];
        I & J -- Generates --> K[Influence Insights & Reports];
    end

    subgraph Prismatic Platform Services
        K -- Stores In --> L[Prismatic Storage];
        K -- Visualized In --> M[Prismatic Web (Dashboard)];
        K -- Exposed Via --> N[Prismatic API (/api)];
        B -- Leverages --> O[Prismatic Algorithms (Graph Theory)];
        B -- Relies On --> P[Prismatic Core (Utilities)];
        K -- Audited By --> Q[Prismatic Audit];
        K -- Guided By --> R[Prismatic AI Alignment Core];
        K -- Checked By --> S[App AI Safety];
        K -- Traced By --> T[App AI Transparency];
        K -- Used By --> U[Prismatic Agents (Strategic)];
        K -- Informs --> V[Prismatic Evil (Counter-Influence)];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style T fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style U fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style V fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```

### 2.2 Key Features

-   **Network Analyzer**: Computes various centrality measures (degree, betweenness, closeness, eigenvector) and structural properties of networks to identify key nodes and communities.
-   **Influence Modeling Algorithms**: Implements models of information and contagion diffusion (e.g., Independent Cascade Model, Linear Threshold Model) to simulate and predict influence propagation.
-   **Influence Quantification**: Assigns quantitative influence scores to individuals, agents, or entities based on network position, activity, and historical impact.
-   **Propagation Pathway Mapping**: Visualizes and analyzes the pathways through which information, ideas, or behaviors spread across networks.
-   **Behavioral Prediction**: Utilizes influence models to predict the likelihood of certain behaviors or outcomes within a network following specific interventions or events.
-   **Adversarial Influence Detection**: Identifies patterns indicative of malicious influence campaigns (e.g., bot networks, coordinated disinformation) by analyzing propagation anomalies and source credibility.
-   **Multi-Domain Adaptability**: Designed to analyze influence across various types of networks, including social media, organizational structures, and inter-agent communication graphs.

---

## 3. Platform Integration & Usage

`prismatic_influence` is a strategic asset for understanding network dynamics, optimizing communication, and developing robust counter-influence strategies across the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: Influence insights (e.g., top influencers, propagation maps, simulation results) and influence campaign management services are exposed via the `prismatic_api`, enabling programmatic access for strategic planning.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers advanced modules on network science, social psychology, influence modeling, and strategic communication in complex systems, utilizing `prismatic_influence` for practical exercises and case studies.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to design new influence models, refine network analysis algorithms, and visualize influence pathways within interactive development environments.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for simulating influence campaigns, stress-testing propagation models under various network conditions, and benchmarking influence detection algorithms against adversarial patterns.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_influence` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: AI agents utilize `prismatic_influence` to identify key stakeholders, optimize communication strategies, predict behavioral responses, or even exert targeted influence in multi-agent coordination scenarios.
-   **[Prismatic Algorithms (`prismatic_algorithms`)]**: `prismatic_influence` extensively consumes algorithms from `prismatic_algorithms` for graph theory operations, centrality calculations, statistical analysis, and machine learning models for behavioral prediction.
-   **[Prismatic Blackboard (`prismatic_blackboard`)]**: Used as a dynamic, shared knowledge space for storing network graphs, influence scores, and propagation events, facilitating multi-agent collaboration on influence analysis.
-   **[Prismatic Deduction (`prismatic_deduction`)]**: Leveraged for logical reasoning about influence claims, detecting inconsistencies in propagation models, or validating the logical integrity of influence strategies.
-   **[Prismatic Evil (`prismatic_evil`)]**: Integrates directly with `prismatic_evil` for studying adversarial influence patterns, developing counter-influence strategies, and understanding the spread of misinformation and propaganda.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that influence analysis and any subsequent actions adhere to ethical guidelines and human values, monitoring for potential manipulative or biased outcomes.
-   **[App AI Safety (`app_ai_safety`)]**: Monitors influence operations for compliance with predefined safety constraints, detecting and mitigating risks related to unintended social impact or ethical violations.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides comprehensive audit trails for all influence analysis activities and propagation events, ensuring accountability and traceability in strategic communication.
-   **[Prismatic Web (`prismatic_web`)]**: The main web interface provides dashboards for visualizing influence networks, tracking propagation dynamics, and analyzing the impact of communication strategies.

### 3.1 Quick Start

#### Analyzing a Network for Key Influencers

```elixir
alias PrismaticInfluence.{NetworkAnalyzer, GraphAdapter}

# Assume 'social_graph_data' is a graph representation (e.g., from app_social_agents)
graph = GraphAdapter.from_social_data(social_graph_data)

# Compute various centrality measures
{:ok, influencer_metrics} = NetworkAnalyzer.compute_centralities(graph)

# Identify top influencers by eigenvector centrality
top_influencers = influencer_metrics
|> Enum.sort_by(&(&1.eigenvector_centrality), :desc)
|> Enum.take(5)

IO.inspect(top_influencers, label: "Top Influencers")
```

#### Simulating Information Propagation

```elixir
alias PrismaticInfluence.PropagatorModel

# Define an initial set of activated nodes and model parameters
initial_activated_nodes = ["node_id_1", "node_id_5"]
model_params = %{
  propagation_threshold: 0.2, # E.g., 20% of neighbors need to be active
  decay_rate: 0.1,
  max_iterations: 10
}

# Simulate propagation over the network graph
{:ok, simulation_results} = PropagatorModel.simulate(graph, initial_activated_nodes, model_params)

# Results include: spread over time, final reach, active nodes per iteration
IO.inspect(simulation_results.final_reach, label: "Final Reach of Influence")
```

---

## 4. Key Modules

-   `PrismaticInfluence.NetworkAnalyzer`: Computes various centrality measures and structural properties of networks.
-   `PrismaticInfluence.PropagatorModel`: Implements algorithms for simulating and predicting information/contagion diffusion.
-   `PrismaticInfluence.ScoreCalculator`: Assigns quantitative influence scores based on complex network metrics and behavioral data.
-   `PrismaticInfluence.BehavioralPredictor`: Utilizes influence models for predicting behaviors or outcomes within networks.
-   `PrismaticInfluence.GraphAdapter`: Provides utilities for converting various data formats into a standardized graph representation.
-   `PrismaticInfluence.CounterInfluence`: Develops strategies for detecting and countering malicious influence campaigns.
-   `PrismaticInfluence.Telemetry`: Integrates with the platform's telemetry system for monitoring influence dynamics.

---

## 5. References

-   [Network Science - Mark Newman](https://www.amazon.com/Networks-Introduction-Mark-Newman/dp/0198805098)
-   [Influence Maximization in Social Networks - Scientific American](https://www.scientificamerican.com/article/the-science-of-social-networks/) (conceptual link)
-   [Social Psychology - Wikipedia](https://en.wikipedia.org/wiki/Social_psychology)
-   [Cognitive Biases - Kahneman & Tversky](https://www.amazon.com/Thinking-Fast-Slow-Daniel-Kahneman/dp/0374533555)
-   **[Back to Apps Overview](../README.md)**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
