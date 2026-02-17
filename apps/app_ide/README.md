# Prismatic IDE (`app_ide`)

## Abstract

Prismatic IDE is a web-based, real-time collaborative Integrated Development Environment tailored for the Prismatic Platform. It provides a seamless experience for developing, testing, and deploying Elixir-based applications, agents, and services within the Prismatic ecosystem. The environment is founded on the principles of Live Programming and remote collaboration, enabling teams to build and iterate on Prismatic components with high velocity and shared context.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Modern software development, especially in complex, distributed systems like the Prismatic Platform, requires rapid iteration and close collaboration. Traditional desktop-based IDEs introduce friction through environment setup, context switching, and a disconnect from the live running system. Prismatic IDE addresses this by embedding the development environment directly within the platform, leveraging concepts from:

- **Live Programming:** Providing immediate feedback and connecting code to its execution, allowing developers to see the impact of their changes in real-time.
- **Collaborative Real-time Editing:** Using operational transformation or CRDTs (Conflict-free Replicated Data Types) to allow multiple developers to edit the same codebase simultaneously, eliminating merge conflicts and enhancing team flow.
- **Language Server Protocol (LSP):** Decoupling language-specific intelligence (autocompletion, diagnostics) from the editor, allowing a single language server to provide rich features to our web-based client.

### 1.2 Algorithmic Approach

- **Operational Transformation (OT):** The core of the real-time collaboration engine uses OT to merge changes from multiple users concurrently, ensuring a consistent state across all connected clients.
- **AST-based Analysis:** The IDE integrates with an Elixir Language Server to perform Abstract Syntax Tree (AST) analysis for deep code intelligence, diagnostics, and refactoring capabilities.

---

## 2. Architecture & Design

### 2.1 System Composition

Prismatic IDE is a Phoenix-based application that integrates a web-based editor with a backend that provides file system access, real-time collaboration, and language intelligence.

```mermaid
graph TD
    subgraph Browser
        A[Monaco Editor] -- WebSocket --> B[Phoenix Channel];
    end
    subgraph "Prismatic IDE (app_ide)"
        B -- PubSub --> C{Collaboration Engine};
        B -- FS Events --> D[File System Watcher];
        B -- LSP --> E[Elixir Language Server];
        D -- Reads/Writes --> F[(Project Files)];
        E -- Analyzes --> F;
    end
    subgraph "Prismatic Platform"
        B -- Deploy/Exec --> G[prismatic_core];
        B -- Docs/Examples --> H[prismatic_academy];
        B -- Experiments --> I[prismatic_labs];
    end
```elixir

### 2.2 Supervision Tree

The application runs under a supervision tree that prioritizes the stability of the collaboration session. The `EditorChannel` processes are supervised with a `transient` restart strategy to ensure that a crash in one user's channel does not affect others. The File System and Language Server connections are supervised with a `restorable` strategy to maintain their state across restarts.

### 2.3 Data Flow

1.  A user types in the Monaco Editor client.
2.  A `text_changed` event is sent via Phoenix Channel to the `EditorChannel` process.
3.  The `CollaborationEngine` receives the event, transforms it, and broadcasts the transformed change to all other subscribed clients.
4.  Upon saving, a `file_saved` event triggers the `FileSystem` module to write the changes to disk.
5.  The `FileSystemWatcher` detects the change and notifies the `ElixirLanguageServer` to re-analyze the file for diagnostics and updated intelligence.
6.  Diagnostics from the Language Server are pushed back to the clients via the Phoenix Channel.

---

## 3. Implementation Details

### 3.1 Key Modules

- `AppIde.Web.EditorChannel`: The core Phoenix Channel that manages real-time communication between the client editor and the backend services. Handles all collaborative editing events.
- `AppIde.CollaborationEngine`: A GenServer responsible for managing collaborative sessions, applying operational transformations, and ensuring document consistency.
- `AppIde.FileSystem`: A module for abstracting file system operations, providing safe read/write access to the project files.
- `AppIde.LanguageServer`: A client for the Elixir Language Server, providing code completion, diagnostics, and go-to-definition features.

### 3.2 State Management

- **Editor State:** The state of each open file (its text content and user cursor positions) is held in the `CollaborationEngine` GenServer. This state is persisted to the file system on explicit save actions.
- **Project File Tree:** The file tree is read from the file system and cached in an ETS table for fast access. A file system watcher keeps the cache in sync.

---

## 4. API Specification

### 4.1 Phoenix Channel API

The `EditorChannel` exposes the following events:

- **IN:** `join_session(file_path)` - A user joins a session for a given file.
- **IN:** `text_changed(diff)` - A user sends a text modification.
- **IN:** `cursor_moved(position)` - A user moves their cursor.
- **IN:** `file_saved` - A user saves the current file.
- **OUT:** `text_updated(diff)` - Broadcasts a transformed text modification to all clients.
- **OUT:** `presence_update(users)` - Broadcasts the list of active users and their cursor positions.
- **OUT:** `diagnostics(errors)` - Pushes language server diagnostics to the client.

---

## 5. Platform Integration & Usage

Prismatic IDE is the central hub for development on the platform. It is designed to be deeply integrated with the other core components.

- **[Prismatic Academy (`/academy`)]**: The Academy provides tutorials and guides that can be directly opened and run within the IDE, offering an interactive learning experience.
- **[Prismatic Labs (`/labs`)]**: New agents and algorithms developed in the IDE can be deployed to the Labs environment for sandboxed experimentation and performance analysis.
- **[Prismatic API (`/api`)]**: The IDE provides built-in code intelligence and documentation for all `prismatic_api` endpoints, accelerating development against the platform's core services.
- **[Prismatic Web (`prismatic_web`)]**: The IDE is served through the main `prismatic_web` application, providing a single, unified interface for the entire platform.

### 5.1 Installation

To include the IDE in the platform, add it to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:app_ide, in_umbrella: true}
    ...
  ]
end
```text

And mount the IDE routes in your main `router.ex`:

```elixir
# in prismatic_web/lib/prismatic_web/router.ex
scope "/ide", AppIde.Web do
  pipe_through :browser
  live "/", EditorLive, :index
end
```elixir

### 5.2 Configuration

```elixir
# config/config.exs
config :app_ide,
  # The path to the root of the projects that can be edited
  workspace_root: File.expand_path("../..", __DIR__),
  # Elixir-LS launch command
  language_server_cmd: "elixir-ls"
```

---

## 6. References

- [Language Server Protocol Specification](https://microsoft.github.io/language-server-protocol/specifications/lsp/3.17/specification/)
- [A Survey of Real-time Collaborative Editing Techniques](https://www.researchgate.net/publication/224213349_A_Survey_of_Real-time_Collaborative_Editing_Techniques)
- **[Back to Apps Overview](../README.md)**

---
---
---
---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
