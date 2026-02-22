# Prismatic Compression (`prismatic_compression`) - Context Compression System

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-AI%20Optimization-blue.svg)]()

## Abstract

`prismatic_compression` is a high-performance, multi-level context compression system designed for optimizing data footprint within the Prismatic Platform. It offers advanced algorithms capable of reducing the size of textual and structured data by ratios up to 20:1 while rigorously guaranteeing a minimum of 80% information retention across all compression levels. This module is critical for enhancing the efficiency of Large Language Model (LLM) context windows, optimizing storage, reducing computational load, and facilitating scalable [Multi-Agent Systems (MAS)](#multi-agent-systems-mas) operations across diverse application domains, thereby improving overall platform performance and resource utilization.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

In modern AI and distributed systems, the sheer volume of data—especially textual contexts for Large Language Models (LLMs) and shared knowledge bases—poses significant challenges for storage, transmission, and computational processing. Unoptimized data handling leads to increased latency, higher costs, and limitations on the complexity of information AI systems can process. `prismatic_compression` addresses these issues by applying principles from:

-   **Information Theory & Data Compression:** Rooted in Shannon's source coding theorem, data compression aims to reduce the number of bits required to represent information. The module explores the fundamental trade-offs between compression ratio (how much data is reduced) and information loss (fidelity to the original). It employs context-aware lossy compression techniques, prioritizing the retention of semantic meaning and structural integrity over bit-perfect reconstruction.
-   **Context Management in LLMs:** Large Language Models operate with a finite "context window," limiting the amount of input text they can process at once. Uncompressed contexts can quickly exhaust these limits, leading to "forgetting" or requiring expensive re-processing. Context compression is a critical strategy for extending the effective context available to LLMs, thereby improving their inference efficiency, reducing token costs, and enabling more complex, long-duration conversations.
-   **Knowledge Distillation & Information Retention:** "Information retention" in `prismatic_compression` is conceptually linked to knowledge distillation, where the most salient features, semantic meaning, or critical decision-relevant information are preserved, even under aggressive lossy compression. This is crucial for ensuring that compressed contexts remain functionally equivalent for AI reasoning. Metrics are used to quantify the quality of this information retention.
-   **Scalability in Distributed Systems:** Reducing the data footprint through effective compression significantly impacts the scalability and performance of distributed systems. Lower data volumes reduce network bandwidth consumption, storage requirements, and the memory footprint of shared knowledge bases (like [Blackboard](#blackboard) systems), directly contributing to improved throughput and reduced latency in multi-agent environments.
-   **Cognitive Load Reduction (for AI):** Just as with humans, an excessive amount of raw, unstructured information can overwhelm an AI system. Compressed, distilled contexts can reduce the "cognitive load" on AI agents, allowing them to process more information, focus on higher-level reasoning, and make more efficient decisions by presenting only the most relevant aspects of a given context.

---

## 2. Architecture & Design

`prismatic_compression` operates as a central, high-performance service, providing multi-level data compression capabilities to various components within the Prismatic Platform.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Data Sources (Producers)
        A[LLM Context (prismatic_claude)] --> B{Prismatic Compression Service};
        C[Knowledge Frames (prismatic_blackboard)] --> B;
        D[Long Documents (prismatic_storage)] --> B;
        E[Agent Messages (prismatic_agents)] --> B;
    end

    subgraph "Prismatic Compression (prismatic_compression)"
        B -- Input Validation --> F[Input Processing & Analysis];
        F -- Selects --> G[Compression Engine (by Level)];
        G -- Applies Algorithms --> H[Compression Algorithms (Light, Medium, Heavy, Extreme)];
        H -- Evaluates --> I[Information Retention Monitor];
        I -- Generates --> J[Compression Result];
    end

    subgraph Data Consumers
        J -- Consumed By --> K[LLM Inference (prismatic_claude)];
        J -- Stored In --> L[Prismatic Storage];
        J -- Transmitted To --> M[Agent Communication (prismatic_agents)];
        J -- Displayed In --> N[Prismatic Web];
        J -- Audited By --> O[Prismatic AI Alignment Core];
    end

    subgraph Core Platform Services
        F & G & H & I -- Relies On --> P[Prismatic Core (Utilities)];
        J -- Exposed Via --> Q[Prismatic API (/api)];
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
```text

### 2.2 Key Features

-   **4 Compression Levels**: Provides configurable compression levels: Light (2:1), Medium (5:1), Heavy (10:1), and Extreme (20:1), allowing fine-grained control over ratio and retention.
-   **Guaranteed Information Retention**: Rigorously ensures a minimum of 80% information retention across all compression levels, critical for preserving semantic meaning and functional integrity.
-   **Self-Referential Compression**: Features the unique capability to compress its own source code, serving as a practical demonstration and continuous self-validation of its effectiveness.
-   **Parallel Processing**: Supports batch compression with configurable concurrency, leveraging the underlying Elixir/OTP capabilities for high-throughput data processing.
-   **Performance Optimized**: Achieves high efficiency with typical processing times of <500ms for 50KB documents, optimized for low-latency applications.
-   **Comprehensive Testing**: Maintained with 100% API test coverage, ensuring reliability and correctness across all compression functions and levels.
-   **Context-Aware Algorithms**: Employs algorithms (e.g., text summarization, entity extraction, semantic embedding) that prioritize the retention of key information for AI reasoning and decision-making.

---

## 3. Platform Integration & Usage

`prismatic_compression` is a fundamental optimization service, crucial for improving the efficiency and scalability of AI-driven operations across the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: Compression services (e.g., document compression, context estimation) are exposed via the `prismatic_api`, enabling programmatic access for various platform components and external applications.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers specialized modules on Information Theory, data compression algorithms, LLM context engineering, and performance optimization techniques, using `prismatic_compression` for practical demonstrations.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to integrate compression into data pipelines, develop new compression algorithms, test their efficiency, and visualize the trade-offs between ratio and retention.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for benchmarking compression performance across diverse data types and loads, evaluating information retention rates rigorously, and stress-testing algorithms under extreme conditions.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_compression` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Claude (`prismatic_claude`)]**: `prismatic_compression` is a primary dependency for `prismatic_claude`, providing essential context compression for managing LLM context windows, reducing token costs, and enabling longer, more coherent conversations.
-   **[Prismatic Blackboard (`prismatic_blackboard`)]**: Leverages `prismatic_compression` to optimize the storage and exchange of knowledge frames and shared context, improving the scalability and responsiveness of multi-agent collaboration.
-   **[Prismatic Storage (`prismatic_storage`)]**: Integrates with `prismatic_storage` to optimize the storage of large documents, historical data, and archival information, reducing storage footprint and improving retrieval efficiency.
-   **[Prismatic 3NL (`prismatic_3nl`)]**: Utilizes compression algorithms to optimize the internal representations of language models and to manage conversation history efficiently within its L3 Language Layer.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that critical safety or alignment-relevant information is not inadvertently lost or distorted during the compression process, safeguarding the integrity of AI decision-making.

### 3.1 Quick Start

#### Basic Compression

```elixir
# Basic compression of a document using the :medium level
{:ok, result} = PrismaticCompression.compress(document, :medium)

# Output includes original size, compressed size, ratio, and retention
IO.puts("Original: #{result.original_size} bytes")
IO.puts("Compressed: #{result.compressed_size} bytes")
IO.puts("Ratio: #{result.compression_ratio}:1")
IO.puts("Retention: #{result.retention_percentage}%")
```text

#### Batch Compression

```elixir
documents = ["doc1_content", "doc2_content", "doc3_content"]
{:ok, results} = PrismaticCompression.compress_batch(documents, :light)
```text

#### Self-Compression (Dogfooding)

```elixir
# Demonstrates the module's ability to compress its own source code
{:ok, result} = PrismaticCompression.compress_self(:heavy)
```

---

## 4. Key Modules

-   `PrismaticCompression.Engine`: Orchestrates the compression process, selects appropriate algorithms based on level.
-   `PrismaticCompression.Algorithm.{Light, Medium, Heavy, Extreme}`: Implementations of specific compression algorithms for each level.
-   `PrismaticCompression.InformationRetention`: Evaluates and guarantees minimum information retention.
-   `PrismaticCompression.InputValidation`: Ensures documents and parameters meet compression criteria.
-   `PrismaticCompression.BatchProcessor`: Manages parallel execution of batch compression tasks.
-   `PrismaticCompression.Metrics`: Collects telemetry on compression performance, ratio, and retention.

---

## 5. References

-   [Information Theory - Wikipedia](https://en.wikipedia.org/wiki/Information_theory)
-   [Data Compression - Wikipedia](https://en.wikipedia.org/wiki/Data_compression)
-   [Context Window in LLMs - Towards Data Science](https://towardsdatascience.com/understanding-the-context-window-in-llms-9104043b174b) (placeholder, link may vary)
-   [Knowledge Distillation - Wikipedia](https://en.wikipedia.org/wiki/Knowledge_distillation)
-   **[Back to Apps Overview](../README.md)**

---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
