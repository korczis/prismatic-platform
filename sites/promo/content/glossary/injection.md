+++
title = "Injection"
weight = 50
[extra]
description = "OWASP Top 10 vulnerability class where untrusted data is sent to an interpreter as part of a command or query, enabling unauthorized code execution."
category = "security"
related_terms = ["sql-injection", "xss", "owasp", "input-validation"]
complexity_level = "intermediate"
platform_integration = "core"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["injection", "security", "OWASP", "SQL injection", "code injection", "glossary", "Prismatic Platform"]
tags = ["glossary", "security"]
quality_score = 75
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Injection - Prismatic Platform"
+++

## Definition & Overview

Injection is a class of security vulnerabilities where an attacker supplies untrusted data that is interpreted as part of a command or query by an interpreter. This family of attacks, consistently ranked as a top risk in the OWASP Top 10, includes SQL injection, NoSQL injection, OS command injection, LDAP injection, and expression language injection. When an application constructs commands by concatenating user input without proper sanitization or parameterization, attackers can alter the intended semantics of the command to access unauthorized data, modify records, or execute arbitrary code on the server.

The impact of injection vulnerabilities ranges from data disclosure to complete system compromise. SQL injection alone has been responsible for some of the largest data breaches in history, exposing hundreds of millions of records. In OSINT and intelligence platforms, injection vulnerabilities are particularly dangerous because they can compromise the integrity of intelligence data, expose sensitive investigation details, or provide attackers with access to surveillance capabilities.

The Prismatic Platform employs multiple layers of defense against injection attacks, including Ecto's parameterized queries, Phoenix's automatic output escaping, input validation at API boundaries, and static analysis through Credo rules. The Color-Team security operations specifically model injection attack scenarios during Red Team exercises to validate defensive measures.

## Technical Deep Dive

Injection attacks exploit the boundary between data and code. In a SQL injection attack, user input intended as data is interpreted as SQL syntax. For example, a login form that constructs `SELECT * FROM users WHERE name = '#{input}'` allows an attacker to supply `' OR '1'='1` to bypass authentication entirely. The fundamental problem is string interpolation of untrusted input into structured languages.

Modern defenses center on parameterized queries (also called prepared statements), where the SQL structure is defined separately from the data values. The database driver sends the query template and parameters independently, making it structurally impossible for parameter values to alter the query's syntax. This is the primary defense employed by Ecto in the Prismatic Platform.

Beyond SQL, injection vectors include OS command injection (when user input is passed to `System.cmd/3` or similar), LDAP injection (in directory service queries), XPath injection (in XML processing), and template injection (in server-side template engines). Each vector requires domain-specific mitigation, but the underlying principle is always the same: never trust user input, and always use structured APIs that separate code from data.

```elixir
# VULNERABLE - Never do this (string interpolation in queries)
# query = "SELECT * FROM dd_entities WHERE name = '#{user_input}'"
# Repo.query!(query)

# SECURE - Ecto parameterized queries (Prismatic Platform standard)
defmodule PrismaticDd.Queries.SecureEntityQuery do
  import Ecto.Query

  alias PrismaticDd.Schemas.EntityRecord

  @spec search_by_name(String.t()) :: Ecto.Query.t()
  def search_by_name(user_input) when is_binary(user_input) do
    sanitized = sanitize_search_term(user_input)

    from e in EntityRecord,
      where: ilike(e.name, ^"%#{sanitized}%"),
      limit: 100,
      select: [:id, :name, :entity_type]
  end

  defp sanitize_search_term(term) do
    term
    |> String.replace("%", "\\%")
    |> String.replace("_", "\\_")
    |> String.slice(0, 200)
  end
end
```

Content Security Policy headers, input length limits, and allowlist-based validation provide additional defense layers. The platform's API gateway validates all incoming parameters against OpenApiSpex schemas before they reach any business logic.

## Architecture & Implementation

The Prismatic Platform's defense-in-depth approach to injection prevention operates at four layers. At the network edge, the API gateway (PrismaticAPI) validates all request parameters against OpenApiSpex schemas, rejecting requests with unexpected types or formats before they reach application code. At the application layer, Ecto's query DSL enforces parameterized queries as the default and only sanctioned method for database interaction. At the output layer, Phoenix's template engine automatically escapes HTML output, preventing stored injection payloads from executing in browsers. At the monitoring layer, the Blue Team's signal aggregator watches for patterns indicative of injection attempts in request logs.

The OSINT toolbox presents a unique challenge because it accepts user-provided search queries that are forwarded to external APIs. The platform sanitizes these inputs at the boundary and uses Tesla's HTTP client with proper URL encoding rather than string concatenation for query parameter construction.

Static analysis via Credo custom checks flags any use of raw SQL strings or `Ecto.Adapters.SQL.query/3` with interpolated strings. The pre-commit hook (Phase 8) blocks commits containing these patterns in application code (whitelisting only migration files and explicit raw SQL modules with documented justification).

## Usage in Prismatic Platform

Input validation is enforced at every system boundary:

```elixir
defmodule PrismaticWeb.Plugs.InputSanitizer do
  @moduledoc """
  Plug that validates and sanitizes incoming request parameters
  to prevent injection attacks at the API boundary.
  """

  import Plug.Conn

  @max_param_length 10_000
  @forbidden_patterns [
    ~r/;\s*(DROP|DELETE|UPDATE|INSERT|ALTER|EXEC)/i,
    ~r/<script[\s>]/i,
    ~r/\$\{.*\}/
  ]

  @spec init(keyword()) :: keyword()
  def init(opts), do: opts

  @spec call(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  def call(conn, _opts) do
    case validate_params(conn.params) do
      :ok ->
        conn

      {:error, reason} ->
        conn
        |> put_status(400)
        |> Phoenix.Controller.json(%{error: "Invalid input", detail: reason})
        |> halt()
    end
  end

  defp validate_params(params) when is_map(params) do
    params
    |> Enum.reduce_while(:ok, fn {_key, value}, :ok ->
      case validate_value(value) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp validate_value(value) when is_binary(value) do
    cond do
      String.length(value) > @max_param_length ->
        {:error, "Parameter exceeds maximum length"}

      Enum.any?(@forbidden_patterns, &Regex.match?(&1, value)) ->
        {:error, "Potentially malicious input detected"}

      true ->
        :ok
    end
  end

  defp validate_value(value) when is_map(value), do: validate_params(value)
  defp validate_value(value) when is_list(value) do
    Enum.reduce_while(value, :ok, fn item, :ok ->
      case validate_value(item) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end
  defp validate_value(_value), do: :ok
end
```

The Red Team specifically models injection scenarios to validate these defenses, and the Purple Team tracks closure status on injection-related findings. Every OSINT adapter that accepts user input includes parameterized query construction as a mandatory implementation requirement.

## Cross-References

- [OWASP](@/glossary/owasp.md) - Security standards body maintaining the Top 10 list
- **Input Validation** - First line of defense against injection
- **SQL Injection** - Most common injection subtype
- **XSS** - Client-side injection variant
- **Penetration Test** - Authorized testing for injection vulnerabilities

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
