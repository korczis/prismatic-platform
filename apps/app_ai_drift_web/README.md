# AI Drift Web (`app_ai_drift_web`) - Real-time Governance Dashboard

[![Phoenix](https://img.shields.io/badge/Phoenix-1.7+-blue.svg)](https://www.phoenixframework.org/)
[![LiveView](https://img.shields.io/badge/LiveView-0.20+-orange.svg)](https://hexdocs.pm/phoenix_live_view/Phoenix.LiveView.html)
[![AIAD](https://img.shields.io/badge/AIAD-Compliant-green.svg)](../../.aiad/README.md)

## Abstract

`app_ai_drift_web` serves as the primary visual interface and real-time governance dashboard for the Prismatic AI Drift platform. It provides diverse stakeholders—including Data Scientists, Risk Managers, and Compliance Officers—with critical, actionable insights into the behavioral characteristics and integrity of deployed Artificial Intelligence models. By leveraging Phoenix LiveView, the dashboard delivers sub-second updates on statistical distribution shifts, cumulative risk accumulation, and governance intent, enabling rapid response to model degradation, policy violations, and potential [AI Alignment Problem](#ai-alignment-problem) issues.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Effective governance of Artificial Intelligence systems in production environments demands not only robust detection mechanisms but also transparent, real-time visualization and actionable reporting. `app_ai_drift_web` addresses these complex requirements by integrating principles from Human-Computer Interaction (HCI), real-time systems, and information visualization:

-   **Human-Computer Interaction (HCI) for AI Governance:** The dashboard design prioritizes minimizing cognitive load and maximizing actionable insights. Visualizations are crafted to highlight statistically significant drift, risk trajectories, and policy adherence, enabling rapid comprehension and decision-making for a diverse user base, from technical experts to compliance personnel.
-   **Real-time Observability & Feedback Loops:** Leveraging Phoenix LiveView, `app_ai_drift_web` establishes persistent, stateful connections between the server and client, ensuring sub-second updates reflecting changes in AI model behavior. This creates a critical real-time feedback loop, essential for agile AI governance and proactive intervention in dynamic operational environments.
-   **Information Visualization & AI Ethics:** The module employs advanced charting and visualization techniques (e.g., interactive density plots, cumulative risk heatmaps, temporal trend analysis) to represent complex statistical data related to AI drift. Ethical considerations in visualization are paramount, ensuring data is presented transparently and without bias, aiding in fair and just AI governance.
-   **Multi-tenancy & Access Control:** Given the sensitive nature of AI model performance and potential compliance implications, the dashboard is designed with robust multi-tenancy and Role-Based Access Control (RBAC) mechanisms. This ensures data isolation between different organizational units and granular control over feature access, safeguarding proprietary information and regulatory compliance.

---

## 2. Architecture & Design

`app_ai_drift_web` is a Phoenix LiveView application that acts as the primary user interface, providing real-time visualization and interaction capabilities for the Prismatic AI Drift platform.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Users
        A[Data Scientists] -- Interact Via --> B[Web Browser];
        C[Risk Managers] -- Interact Via --> B;
        D[Compliance Officers] -- Interact Via --> B;
    end

    subgraph "Prismatic AI Drift Web (app_ai_drift_web)"
        B -- Phoenix LiveView --> E{PrismaticWeb.Endpoint};
        E -- Consumes Data From --> F[Prismatic API (/api)];
        E -- Queries --> G[App AI Drift (app_ai_drift)];
        E -- Complements --> H[Prismatic Web (prismatic_web)];
    end

    subgraph Prismatic Platform Backend
        F -- Data Source --> I[App AI Drift (app_ai_drift)];
        G -- Data Source --> J[Prismatic Storage];
        H -- Hosts --> K[Prismatic IDE (/ide)];
        H -- Hosts --> L[Prismatic Academy (/academy)];
        H -- Hosts --> M[Prismatic Labs (/labs)];
        I -- Relies On --> N[Prismatic Core];
        I -- Interacts With --> O[Prismatic Agents];
        I -- Alerts --> P[Prismatic AI Alignment Core];
    end

    style E fill:#fff,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **Multi-Dimensional Observability**:
    -   **Real-time Drift Visualization** - Dynamic charts for KS-test, PSI, and Jensen-Shannon divergence.
    -   **Risk Heatmaps** - Visual representation of multi-dimensional risk scores (Magnitude, Confidence, Temporal, Business, Quality).
    -   **Baseline Comparison** - Side-by-side analysis of current distributions against initial, rolling, and seasonal baselines.
-   **Governance Orchestration**:
    -   **Decision Registry Interface** - View and manage AI system identities and lifecycles.
    -   **Narrative Explorer** - Human-readable governance reports generated by the `NarrativeGenerator`.
    -   **Alert Management** - Track alert routing and stakeholder notifications.
-   **Security & Multi-Tenancy**:
    -   **Tenant Isolation** - Secure, separate views for each tenant's AI ecosystem.
    -   **RBAC Enforcement** - Granular control over dashboard features based on user roles (Admin, Analyst, Viewer, Auditor).
    -   **Encrypted Data Handling** - Compliant visualization of sensitive model metrics.

---

## 3. Platform Integration & Usage

`app_ai_drift_web` is the user's window into the health and governance of AI models within the Prismatic Platform, deeply integrated with core services and other applications.

-   **[App AI Drift (`app_ai_drift`)]**: This module directly consumes the detection engine and algorithms provided by `app_ai_drift`, translating raw drift metrics into compelling visual narratives and actionable governance insights.
-   **[Prismatic API (`/api`)]**: The dashboard communicates extensively with the `prismatic_api` to fetch real-time drift metrics, risk scores, configuration details, and to submit governance actions (e.g., triggering model retraining, acknowledging alerts).
-   **[Prismatic Academy (`/academy`)]**: The Academy provides specialized courses on interpreting AI drift visualizations, understanding model risks, and utilizing the dashboard's governance features effectively.
-   **[Prismatic IDE (`/ide`)]**: Developers working in the IDE can access specialized views within the `app_ai_drift_web` dashboard to configure drift detection for models under development and visualize the impact of code changes on potential drift.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment can simulate various drift scenarios, with `app_ai_drift_web` providing real-time visualization of the simulated drift detection and the effectiveness of intervention strategies.
-   **[Prismatic Core (`prismatic_core`)]**: `app_ai_drift_web` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Web (`prismatic_web`)]**: As a Phoenix LiveView application, `app_ai_drift_web` often runs within the broader `prismatic_web` framework, leveraging its user management, authentication, and overall UI consistency.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: The dashboard visually represents the alignment status of AI models, leveraging data from `prismatic_ai_alignment_core` to highlight potential misalignments and facilitate interventions.

### 3.1 Local Development

1.  Ensure `app_ai_drift` is running.
2.  Install dependencies:

    ```bash
    cd apps/app_ai_drift_web
    mix deps.get
    npm install --prefix assets
    ```text

3.  Start the Phoenix server:

    ```bash
    mix phx.server
    ```

4.  Access the dashboard at `http://localhost:4000/ai-drift`.

---

## 4. Architecture

### 4.1 Tech Stack

-   **Web Framework**: Phoenix 1.7
-   **UI Architecture**: Phoenix LiveView (real-time, server-pushed updates)
-   **Styling**: Tailwind CSS with Prismatic design tokens
-   **Visualizations**: Chart.js / Vega-Lite for advanced statistical plotting
-   **State Management**: Distributed state through `app_ai_drift` GenServers

---

## 5. Doctrine Compliance

This application adheres to the **NO MERCY, NO DOUBTS** doctrine:

-   **Evidence-Based Visualization**: Only displays metrics backed by statistical significance.
-   **Zero-Trust UI**: Strict RBAC and tenant isolation on every LiveView mount.
-   **Non-Conclusion Integrity**: Displays platform boundaries as defined in the `NonConclusionRegistry`.

---

## 6. References

-   [Human-Computer Interaction - Wikipedia](https://en.wikipedia.org/wiki/Human%E2%80%93computer_interaction)
-   [Phoenix LiveView Documentation](https://hexdocs.pm/phoenix_live_view/)
-   [Information Visualization - Wikipedia](https://en.wikipedia.org/wiki/Information_visualization)
-   **[Back to Apps Overview](../README.md)**

---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
