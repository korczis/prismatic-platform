# Prismatic Release Web (`prismatic_release_web`)

## Abstract

Prismatic Release Web provides the LiveView-based web interface for the platform's release management system. It offers an interactive dashboard for viewing, managing, and tracking software releases across the Prismatic Platform, building on top of the Prismatic Release Management backend.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Release management in complex umbrella applications requires visibility into release status, version tracking, and deployment coordination. Prismatic Release Web provides the human interface for these operations through real-time LiveView dashboards.

### 1.2 Algorithmic Approach

- **LiveView Real-Time Updates**: Server-pushed updates for release status changes
- **Release Pipeline Visualization**: Visual representation of release stages and gates

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[Release Web] --> B[Index LiveView]
    B --> C[Release Management Backend]
    A --> D[Application Supervisor]
```

### 2.2 Supervision Tree

Minimal supervision with an Application module for LiveView process management.

### 2.3 Data Flow

1. User accesses the release dashboard via LiveView
2. LiveView mounts and subscribes to release events
3. Release data is fetched from Prismatic Release Management backend
4. Real-time updates pushed to browser via WebSocket

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticReleaseWeb`: Main module
- `PrismaticReleaseWeb.Application`: OTP application supervisor
- `PrismaticReleaseWeb.Live.Release.IndexLive`: Release listing and management dashboard

### 3.2 State Management

- **LiveView State**: Socket assigns with release data and filter state
- **Backend State**: Delegated to Prismatic Release Management

---

## 4. API Specification

### 4.1 Public Interface

LiveView-based interface; no programmatic API. Routes are mounted within Prismatic Web.

---

## 5. Platform Integration

- **[Prismatic Release Management](../prismatic_release_management/README.md)**: Backend release data and operations
- **[Prismatic Web](../prismatic_web/README.md)**: Host application for LiveView routes

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_release_web, in_umbrella: true}
```

---

## 7. References

- [Phoenix LiveView](https://hexdocs.pm/phoenix_live_view/)
- [Release Management](https://en.wikipedia.org/wiki/Release_management)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)
