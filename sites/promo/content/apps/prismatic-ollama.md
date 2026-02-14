+++
title = "Prismatic Ollama"
weight = 25
[extra]
icon = "sparkles"
color = "emerald"
description = "Local AI integration with Ollama for sovereign, on-premise language model inference"
category = "AI"
files = "185"
status = "Production"
+++

## Overview

Prismatic [Ollama](@/glossary/ollama.md) provides the platform's local AI [inference](@/glossary/inference.md) capability through integration with Ollama. It enables sovereign, on-premise language model usage without sending data to external cloud providers. The module manages model lifecycle, request routing, response processing, and quality gate enforcement for AI-generated outputs.

## Key Features

### Model Management
- Automatic model discovery and health checking
- Model pull, update, and removal orchestration
- Memory-aware model loading and unloading
- Multi-model concurrent serving

### Inference Pipeline
- Structured prompt templates with variable injection
- Response parsing and structured extraction
- Quality gate enforcement on AI outputs
- Automatic retry with model fallback

### Supported Models
- **qwen3-coder** (7B) - Code generation, under 3s response
- **gpt-oss:20b** (20B) - General intelligence, under 5s response
- **deepseek-coder** (6.7B) - Code analysis, under 3s response

## Architecture

```
Request → Prompt Template → Ollama API → Response Parser → Quality Gate → Result
              ↓                              ↓                 ↓
         Variable          Model Selection    Structured     Pass/Fail
         Injection         & Load Balancing   Extraction     + Fallback
```

## Usage

```elixir
# Generate code
{:ok, code} = PrismaticOllama.generate("Write an Elixir GenServer for rate limiting",
  model: "qwen3-coder")

# Analyze code quality
{:ok, analysis} = PrismaticOllama.analyze(source_code,
  model: "deepseek-coder",
  task: :quality_review)

# Structured extraction
{:ok, entities} = PrismaticOllama.extract(text,
  model: "gpt-oss:20b",
  schema: entity_schema)
```

## Performance

| Model | Size | Response | Memory | Accuracy |
|-------|------|----------|--------|----------|
| qwen3-coder | 7B | < 3s | < 8GB | > 85% |
| gpt-oss:20b | 20B | < 5s | < 16GB | > 90% |
| deepseek-coder | 6.7B | < 3s | < 8GB | > 85% |
