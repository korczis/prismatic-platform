# Aplikace Prismatic Hawkeye Web — Webové rozhraní a API brána pro Visitor Intelligence (Prismatic Hawkeye Web)

## 🇨🇿 Manažerské shrnutí

### Co je `prismatic_hawkeye_web`

`prismatic_hawkeye_web` je dedikovaná Phoenix LiveView webová aplikace v rámci Prismatic Platformy, která slouží jako primární uživatelské rozhraní a API brána pro doménu Hawkeye Visitor Intelligence. Záměrem modulu je přenášet komplexní behaviorální data a probabilistické závěry vyprodukované jádrem `prismatic_hawkeye` do podoby srozumitelných, akčních dashboardů. Mezi plánované klíčové funkce patří návštěvnická analytika v reálném čase, interaktivní session replays s kompletním přehráním uživatelské cesty, vizualizace inferovaných profilů rozhodovatelů (role, vliv, zájmy, konfidence), privacy-compliant správa souhlasů a granulární řízení přístupu k citlivým údajům, a také kompletní billing a subscription rozhraní pro Hawkeye-specifické předplatné a fakturaci.

### Architektonická izolace a real-time UX

Architektonicky je `prismatic_hawkeye_web` záměrně izolovaný od hlavní platformové webové aplikace `prismatic_web`. Tato izolace umožňuje nezávislý deploy, optimalizované škálování pro provoz dominovaný návštěvnickými událostmi a přísnější kontrolu nad prezentací citlivých dat. Aplikace má vlastní HTTP endpoint, vlastní jmenný prostor session a vlastní router, čímž se odděluje od hlavního provozu platformy a získává prostor pro samostatné SLO a bezpečnostní politiky. Phoenix LiveView 1.1 zajišťuje sub-sekundové aktualizace bez nutnosti rozsáhlého JavaScriptu, čímž poskytuje rich real-time UX s minimální klientskou stopou. Modul využívá sdílené UI komponenty z `prismatic_web` (TailwindCSS, Flowbite design systém) a autentizaci přes `prismatic_auth` s rolemi a granulárním RBAC.

### Privacy-by-design a soulad s regulacemi

Striktní privacy-by-design je integrální součástí návrhu UI. Anonymizace, agregace, explicitní souhlas uživatele a granulární kontroly přístupu jsou zabudovány do každé komponenty zobrazující návštěvnická data. Modul je navržen pro plný soulad s GDPR, včetně práva na výmaz, přenositelnosti a transparentnosti zpracování. Všechny uživatelské akce v rozhraní — přihlášení, dotazy na dashboardy, session replay přehrávání i administrativní operace — jsou auditovány přes `prismatic_audit` s nezměnitelným záznamem pro forenzní analýzu a compliance. Etická prezentace zpravodajství a mitigace bias ve vizualizacích jsou řízeny přes `prismatic_ai_alignment_core` a monitorovány skrze `app_ai_safety` a `app_ai_transparency`.

### Stav a pozice v platformě

Stav modulu: aktuálně foundational skeleton (Phoenix 1.8 + LiveView 1.1) — popisovaná architektura reprezentuje plánovanou cílovou funkcionalitu v souladu s feature-freeze politikou. Klíčové moduly v plánu zahrnují `Endpoint` (HTTP s vyhrazeným portem), `Router` (dashboardy, analytika, administrace), `DashboardLive` (real-time analytika), `SessionReplayLive` (přehrávání návštěv), `BillingLive` (předplatné a fakturace), `PrivacyControlsLive` (souhlasy a privacy nastavení) a sdílené komponenty. V provozním cílovém stavu modul slouží jako most mezi probabilistickou inferencí v `prismatic_hawkeye` a koncovými uživateli — analytiky, marketingovými profesionály a vlastníky byznysu, kteří potřebují akční vhled do návštěvnického chování bez kompromisu na soukromí a bez nutnosti hloubkové datové gramotnosti.

## Original English content

# Prismatic Hawkeye Web (`prismatic_hawkeye_web`) - Visitor Intelligence UI & API Gateway

> **NOTE**: This module is currently a foundational skeleton with no runtime impact. The architecture and capabilities described below represent its **intended design and future role** within the Prismatic Platform, adhering to the **MANDATORY FEATURE FREEZE** notice.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-Foundational%20Skeleton-yellow.svg)]()
[![Domain](https://img.shields.io/badge/Domain-visitor%20intelligence-blue.svg)]()

## Abstract

`prismatic_hawkeye_web` is designed as the dedicated web application within the Prismatic Platform, serving as the primary user interface and API gateway for Hawkeye's visitor intelligence domain. Its envisioned role is to provide intuitive, real-time visitor analytics dashboards, interactive session replay functionalities, privacy-compliant visitor tracking interfaces, and robust billing/subscription management. Leveraging Phoenix LiveView for rich, interactive experiences, this module aims to translate complex behavioral data and probabilistic inferences (from `prismatic_hawkeye`) into actionable insights, ensuring a data-driven approach to visitor engagement and strategic decision support within a secure and compliant web architecture.

---

## 1. Theoretical Foundation

### 1.1 Problem Statement

Transforming raw visitor data and complex probabilistic inferences into digestible, actionable intelligence for human users requires a sophisticated web interface that prioritizes clarity, interactivity, and privacy. Traditional web development approaches often struggle to deliver real-time insights or maintain strict compliance. `prismatic_hawkeye_web` addresses these by integrating principles from Human-Computer Interaction (HCI), real-time web architectures, and privacy-by-design:

-   **Human-Computer Interaction (HCI) for Intelligence Dashboards:** The interface design will be optimized to minimize cognitive load and maximize the accessibility of actionable insights for intelligence analysts, marketing professionals, and business stakeholders. This involves intuitive navigation, clear information visualization, and interactive data exploration tools tailored for behavioral analytics and probabilistic inference results.
-   **Real-time Web Applications (Phoenix LiveView):** Leveraging Phoenix LiveView, `prismatic_hawkeye_web` will deliver rich, interactive, and real-time user experiences with minimal JavaScript. This architecture allows for sub-second updates to analytics dashboards, session replays, and visitor tracking interfaces, creating immediate feedback loops essential for dynamic visitor intelligence.
-   **Privacy-Preserving UI Design:** The user interface will strictly adhere to privacy-by-design principles, emphasizing techniques like data anonymization, aggregation, explicit consent management controls, and granular access features in the UI. This ensures that sensitive visitor data is presented responsibly and in compliance with regulations (e.g., GDPR), fostering trust and ethical usage.
-   **Architectural Isolation for Scalability & Compliance:** The decision to isolate Hawkeye's web application (`prismatic_hawkeye_web`) from the main platform web application (`prismatic_web`) is a strategic one. This separation enables independent deployment, optimized scaling for visitor-heavy traffic, and allows for stricter control over data presentation and access for enhanced security and compliance auditing specific to visitor intelligence.
-   **API Gateway & Domain Separation:** `prismatic_hawkeye_web` will function as a dedicated API gateway for the Hawkeye domain, consuming domain-specific logic from `prismatic_hawkeye` and interacting with the broader platform services via `prismatic_api`. This ensures a clear separation of concerns between the presentation layer, domain logic, and core platform functionalities.

---

## 2. Architecture & Design

`prismatic_hawkeye_web` is envisioned as the user-facing web application for the Hawkeye domain, providing interactive dashboards and interfaces powered by `prismatic_hawkeye`'s domain logic.

### 2.1 System Composition (Intended Architecture)

```mermaid
graph TD
    subgraph User Interaction
        A[Web Browser] --> B{Phoenix LiveView Client};
    end

    subgraph "Prismatic Hawkeye Web (prismatic_hawkeye_web)"
        B -- Renders UI & Handles Events --> C[LiveView Controllers & Components];
        C -- Queries/Commands --> D[Hawkeye API Gateway];
        D -- For Domain Logic --> E[Prismatic Hawkeye (Domain App)];
        D -- For Platform Services --> F[Prismatic API (/api)];
        C -- Utilizes --> G[Shared UI Components (prismatic_web)];
        C -- Authentication Via --> H[Prismatic Auth];
    end

    subgraph Prismatic Platform Backend Services
        E -- Provides Visitor Intelligence --> I[Visitor Data Store (prismatic_storage)];
        E -- Provides Probabilistic Inference --> J[Probabilistic Inference Engine];
        F -- Connects To --> K[Platform Core Services];
        H -- Validates --> L[User Credentials];
        C -- Logs Events To --> M[Prismatic Audit];
        D -- Guided By --> N[Prismatic AI Alignment Core];
        D -- Checked By --> O[App AI Safety];
        D -- Audited By --> P[App AI Transparency];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style C fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style D fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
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
```

### 2.2 Key Features (Envisioned)

-   **Real-time Visitor Analytics Dashboards**: Interactive dashboards (powered by [Phoenix LiveView](#liveview)) displaying key visitor metrics, engagement trends, and inferred insights with sub-second updates.
-   **Session Replay & Tracking UI**: User interface for replaying historical visitor sessions, understanding user journeys, and tracking individual visitor behavior in a privacy-compliant manner.
-   **Probabilistic Profile Visualization**: Dashboards for visualizing inferred decision-maker profiles, including roles, influence scores, interests, and confidence levels.
-   **Privacy-Compliant Data Interface**: Controls and displays emphasizing data minimization, aggregation, anonymization, and explicit consent for visitor data access.
-   **Billing & Subscription Management UI**: Web interface for managing Hawkeye-specific subscriptions, usage, and billing details.
-   **Dedicated HTTP Endpoint**: Provides a separate, dedicated HTTP endpoint and session namespace for Hawkeye's web interface, isolated from the main platform web application.

---

## 3. Platform Integration & Usage

`prismatic_hawkeye_web` is envisioned as the primary user interface for all Hawkeye-related visitor intelligence and management activities within the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: The web application will serve as an API gateway for Hawkeye, consuming data from the `prismatic_api` for its dashboards and potentially exposing specialized Hawkeye web functionalities.
-   **[Prismatic Academy (`/academy`)]**: The Academy will offer specialized modules on UI/UX design for analytics dashboards, data visualization best practices, and privacy-preserving web development, showcasing Hawkeye's interface.
-   **[Prismatic IDE (`/ide`)]**: Developers will use the IDE to develop UI components, refine dashboard layouts, and design custom analytics visualizations for Hawkeye's web interface.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment will be utilized for stress-testing UI responsiveness under high data loads, simulating complex visitor behavior scenarios, and evaluating user experience for intelligence consumption.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_hawkeye_web` will rely on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Hawkeye (`prismatic_hawkeye`)]**: This module will be the primary backend for `prismatic_hawkeye_web`, providing the domain logic, probabilistic inference capabilities, and visitor intelligence data.
-   **[Prismatic Web (`prismatic_web`)]**: While `prismatic_hawkeye_web` is isolated, it will leverage shared UI components, design systems (e.g., TailwindCSS/Flowbite), and potentially authentication services from `prismatic_web` to maintain brand and UX consistency.
-   **[Prismatic Auth (`prismatic_auth`)]**: Essential for user authentication and enforcing role-based access control (RBAC) to sensitive visitor intelligence and administrative functionalities within the web interface.
-   **[Prismatic Audit (`prismatic_audit`)]**: All user interactions, data accesses, and administrative actions performed through the web interface will be meticulously logged by `prismatic_audit`, providing a comprehensive audit trail for compliance and security oversight.
-   **[Prismatic Storage (`prismatic_storage`)]**: User preferences, dashboard configurations, and potentially aggregated analytics results will be persisted and managed by `prismatic_storage`.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Will guide the design of the UI to ensure ethical presentation of intelligence, responsible data access, and mitigation of potential biases in visualization.
-   **[App AI Safety (`app_ai_safety`)]**: Will monitor user interactions within the web interface for safety-critical operations or compliance violations related to visitor data handling.
-   **[App AI Transparency (`app_ai_transparency`)]**: Will provide comprehensive audit trails for all data accessed and decisions displayed through the web interface, ensuring accountability and traceability in visitor intelligence.

### 3.1 Local Development (Current Skeleton Status)

```bash
# Basic test suite validates placeholder modules:
cd apps/prismatic_hawkeye_web && mix test
```

---

## 4. Key Modules (Envisioned)

-   `PrismaticHawkeyeWeb.Endpoint`: Phoenix HTTP endpoint with dedicated port and session namespace.
-   `PrismaticHawkeyeWeb.Router`: Manages routes for dashboards, analytics, and administrative interfaces.
-   `PrismaticHawkeyeWeb.DashboardLive`: LiveView components for real-time visitor analytics dashboards.
-   `PrismaticHawkeyeWeb.SessionReplayLive`: LiveView for interactive session replay and visitor journey visualization.
-   `PrismaticHawkeyeWeb.BillingLive`: LiveView for subscription and billing management.
-   `PrismaticHawkeyeWeb.PrivacyControlsLive`: UI components for user consent and data privacy settings.
-   `PrismaticHawkeyeWeb.Components`: Shared UI components and helpers built with Phoenix LiveView.

---

## 5. References

-   [Phoenix LiveView Documentation](https://hexdocs.pm/phoenix_live_view/)
-   [Human-Computer Interaction - Wikipedia](https://en.wikipedia.org/wiki/Human%E2%80%93computer_interaction)
-   [Privacy by Design - Ann Cavoukian](https://www.ipc.on.ca/wp-content/uploads/resources/7foundationalprinciples.pdf)
-   [GDPR - Official Text](https://gdpr-info.eu/)
-   **[Back to Apps Overview](../README.md)**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_hawkeye`](../prismatic_hawkeye/README.md)

### Sibling Apps — Hawkeye Threat Intel

- [`prismatic_hawkeye`](../prismatic_hawkeye/README.md)
- `prismatic_hawkeye_web` _(this app)_


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticHawkeyeWeb`
- `PrismaticHawkeyeWeb.Application`
- `PrismaticHawkeyeWeb.Auth`
- `PrismaticHawkeyeWeb.CoreComponents`
- `PrismaticHawkeyeWeb.Endpoint`
- `PrismaticHawkeyeWeb.HawkeyeAuthController`
- `PrismaticHawkeyeWeb.HawkeyeAuthHTML`
- `PrismaticHawkeyeWeb.HawkeyeDashboardController`
- `PrismaticHawkeyeWeb.HawkeyeDashboardHTML`
- `PrismaticHawkeyeWeb.HealthController`
- `PrismaticHawkeyeWeb.Layouts`
- `PrismaticHawkeyeWeb.PageController`
- `PrismaticHawkeyeWeb.PageHTML`
- `PrismaticHawkeyeWeb.Router`
<!-- /RDME:MODULE-INDEX -->
