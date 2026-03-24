# Prismatic Code Components (`prismatic_code_components`)

## Abstract

Prismatic Code Components provides reusable Phoenix LiveView components for rendering and interacting with source code across the Prismatic Platform. It offers syntax-highlighted code blocks, inline code editors, and code-centric UI elements designed for integration into dashboards, IDEs, and educational interfaces. The library ensures consistent code presentation throughout the platform with support for multiple programming languages.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Consistent code rendering across a large platform requires standardized components that handle syntax highlighting, theming, copy-to-clipboard, line numbering, and responsive layout. Prismatic Code Components centralizes these concerns into a single reusable library.

### 1.2 Algorithmic Approach

- **Component Composition**: Phoenix function components with configurable slots and attributes
- **Syntax Highlighting**: Server-side tokenization for supported languages

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[Code Components Library] --> B[CodeBlock Component]
    A --> C[Application Supervisor]
    B --> D[Syntax Highlighter]
    B --> E[Theme Engine]
```

### 2.2 Supervision Tree

Minimal supervision with an Application module for any stateful component services.

### 2.3 Data Flow

1. LiveView or HEEx template renders a code component with source code and language
2. Component applies syntax highlighting and theming
3. Rendered HTML with appropriate CSS classes is returned

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticCodeComponents`: Main module and public API
- `PrismaticCodeComponents.Application`: OTP application supervisor
- `Components.CodeBlock`: Primary code rendering component with syntax highlighting

### 3.2 State Management

Stateless function components; no persistent state required.

---

## 4. API Specification

### 4.1 Public Interface

```elixir
# Phoenix function component
attr :language, :string, default: "elixir"
attr :code, :string, required: true
attr :line_numbers, :boolean, default: true
def code_block(assigns)
```

---

## 5. Platform Integration

- **[Prismatic Web](../prismatic_web/README.md)**: Primary consumer for code rendering in dashboards
- **[Prismatic Academy](../prismatic_academy/README.md)**: Code exercises and kata display
- **[Prismatic IDE](../app_ide/README.md)**: Inline code preview components

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_code_components, in_umbrella: true}
```

### 6.2 Examples

```heex
<PrismaticCodeComponents.code_block language="elixir" code={@source_code} />
```

---

## 7. References

- [Phoenix LiveView Components](https://hexdocs.pm/phoenix_live_view/Phoenix.Component.html)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)
