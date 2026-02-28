# Czech Legal Adapters Mycelial Network Pattern

**Version**: 1.0.0 **Created**: 2025-12-18 **Pattern ID**: `mycelial:czech-legal-adapters`
**Category**: `osint_adapters` **Mycelial Connected**: true

## Pattern Specification

`pattern-spec yaml id: "czech-legal-adapters-mycelial" version: "1.0.0" type: "mycelial_network" category: "osint_adapters" domain: "czech_legal" searchable: true extractable: true auto_propagate: true cross_adapter_learning: true drift_detection: true adapters: - id: "ares" module: "PrismaticOsintSources.Adapters.Czech.Ares" source_url: "https://ares.gov.cz" data_type: "business_registry" - id: "isir" module: "PrismaticOsintSources.Adapters.Czech.Isir" source_url: "https://isir.justice.cz" data_type: "insolvency_registry" - id: "justice" module: "PrismaticOsintSources.Adapters.Czech.Justice" source_url: "https://or.justice.cz" data_type: "commercial_register" - id: "commercial_register" module: "PrismaticOsintSources.Adapters.Czech.CommercialRegister" source_url: "https://or.justice.cz" data_type: "commercial_register" - id: "court_cases" module: "PrismaticOsintSources.Adapters.Czech.CourtCases" source_url: "https://infosoud.justice.cz" data_type: "litigation" - id: "executors" module: "PrismaticOsintSources.Adapters.Czech.Executors" source_url: "https://ekcr.cz" data_type: "enforcement" - id: "cnb" module: "PrismaticOsintSources.Adapters.Czech.Cnb" source_url: "https://apl.cnb.cz" data_type: "financial_registry" - id: "hlidac_statu" module: "PrismaticOsintSources.Adapters.Czech.HlidacStatu" source_url: "https://www.hlidacstatu.cz" data_type: "government_contracts" - id: "rejstrik_firem" module: "PrismaticOsintSources.Adapters.Czech.RejstrikFirem" source_url: "https://rejstrik-firem.kurzy.cz" data_type: "company_registry" chemical_signals: - signal: "drift_detected" strength: "strong" propagation: "all_adapters" - signal: "fix_propagated" strength: "moderate" propagation: "similar_adapters" - signal: "health_degraded" strength: "strong" propagation: "domain_aggregate"`

---

## 1. Shared HTML Parsing Utilities

All Czech legal adapters share common HTML parsing patterns for Czech government websites.

### 1.1 Common Parsing Functions

```yaml
shared_functions:
  extract_text:
    description: "Extract text from HTML elements using Floki"
    used_by: [justice, court_cases, isir, executors]
    implementation: |
      defp extract_text(document, selectors) when is_binary(selectors) do
        selectors
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.find_value(fn selector ->
          case Floki.find(document, selector) do
            [] -> nil
            [element | _] -> extract_text_from_element(element)
          end
        end)
      end

  parse_czech_date:
    description: "Parse Czech date formats (DD.MM.YYYY)"
    used_by: [all]
    implementation: |
      def parse_czech_date(date_string) do
        case Regex.run(~r/(\d{1,2})\.\s*(\d{1,2})\.\s*(\d{4})/, date_string) do
          [_, day, month, year] ->
            Date.new(
              String.to_integer(year),
              String.to_integer(month),
              String.to_integer(day)
            )
          _ -> nil
        end
      end

  parse_monetary_value:
    description: "Parse Czech monetary values (CZK/Kc)"
    used_by: [justice, commercial_register, ares]
    implementation: |
      def parse_monetary_value(text) do
        case Regex.run(~r/([\d\s]+)\s*(?:Kc|CZK)/i, text) do
          [_, amount] ->
            amount
            |> String.replace(~r/\s/, "")
            |> String.to_integer()
          _ -> nil
        end
      end

  extract_ico:
    description: "Extract 8-digit Czech company ID (ICO)"
    used_by: [all]
    implementation: |
      def extract_ico(text) do
        case Regex.run(~r/ICO[^:]*:?\s*(\d{8})/i, text) do
          [_, ico] -> ico
          _ -> nil
        end
      end
```

### 1.2 HTML Selector Patterns

```yaml
selector_patterns:
  company_name:
    selectors:
      - "h1"
      - ".nazev-subjektu"
      - ".company-name"
      - "td:contains('Nazev') + td"

  registration_data:
    selectors:
      - ".registrace"
      - ".registration-info"
      - "table.registrace"

  statutory_body:
    selectors:
      - ".statutarni-organ"
      - "table.statutarni-organ tr"
      - ".jednatel"

  shareholders:
    selectors:
      - "div.vr-child"
      - ".spolecnik"
      - "table.shareholders tr"

  court_info:
    selectors:
      - ".court-name"
      - ".rejstrikovy-soud"
      - "td:contains('Soud') + td"
```

---

## 2. Drift Detection Patterns

### 2.1 Drift Detection Algorithm

```yaml
drift_detection:
  check_interval: "6_hours"
  confidence_threshold: 0.7

  indicators:
    html_structure_change:
      weight: 0.4
      description: "HTML structure differs from known patterns"
      detection: |
        # Compare expected selectors against actual HTML
        expected_selectors = get_expected_selectors(adapter)
        actual_elements = Floki.find(html, expected_selectors)

        if Enum.empty?(actual_elements) do
          {:drift, :html_structure_change, confidence: 0.9}
        end

    data_format_change:
      weight: 0.3
      description: "Data format differs from expected pattern"
      detection: |
        # Validate extracted data against expected schema
        case validate_extracted_data(data, schema) do
          {:error, mismatches} -> {:drift, :data_format_change, mismatches}
          :ok -> :no_drift
        end

    response_pattern_change:
      weight: 0.2
      description: "HTTP response patterns changed"
      detection: |
        # Check status codes, headers, content-type
        if response.status != expected_status do
          {:drift, :response_pattern_change}
        end

    rate_limit_change:
      weight: 0.1
      description: "Rate limiting behavior changed"
      detection: |
        # Monitor rate limit responses over time
        if increased_rate_limit_errors?(adapter) do
          {:drift, :rate_limit_change}
        end
```

### 2.2 Drift Response Actions

```yaml
drift_response:
  automatic_actions:
    - action: "emit_signal"
      signal: "drift_detected"
      payload:
        adapter: "{adapter_id}"
        drift_type: "{drift_type}"
        confidence: "{confidence}"

    - action: "log_drift"
      level: "warning"
      message: "Drift detected in {adapter_id}: {drift_type}"

    - action: "notify_similar_adapters"
      condition: "drift_type in [:html_structure_change, :data_format_change]"
      adapters: "get_similar_adapters(adapter_id)"

  manual_review_triggers:
    - condition: "confidence > 0.9"
    - condition: "multiple_drift_types"
    - condition: "drift_persists > 24_hours"
```

---

## 3. Cross-Adapter Learning

### 3.1 Adapter Similarity Groups

```yaml
similarity_groups:
  justice_ministry:
    description: "Adapters using Justice Ministry infrastructure"
    adapters: [justice, commercial_register, court_cases, isir]
    shared_patterns:
      - session_management
      - rate_limiting
      - html_parsing
      - error_handling
    propagation_priority: high

  government_registries:
    description: "Official government registry systems"
    adapters: [ares, cnb, executors]
    shared_patterns:
      - api_authentication
      - xml_parsing
      - data_validation
    propagation_priority: medium

  third_party_aggregators:
    description: "Third-party data aggregators"
    adapters: [hlidac_statu, rejstrik_firem]
    shared_patterns:
      - api_endpoints
      - json_parsing
      - rate_limiting
    propagation_priority: low
```

### 3.2 Fix Propagation Rules

```yaml
fix_propagation:
  trigger_conditions:
    - type: "drift_resolved"
      propagate_to: "similar_adapters"

    - type: "selector_updated"
      propagate_to: "same_source_adapters"

    - type: "rate_limit_adjusted"
      propagate_to: "same_group_adapters"

  propagation_algorithm: |
    def propagate_fix(source_adapter, fix_type, fix_data) do
      similar_adapters = get_similar_adapters(source_adapter)

      Enum.each(similar_adapters, fn adapter ->
        case can_apply_fix?(adapter, fix_type) do
          true ->
            apply_fix(adapter, fix_data)
            emit_signal(:fix_propagated, %{
              source: source_adapter,
              target: adapter,
              fix_type: fix_type
            })

          false ->
            Logger.info("Fix not applicable to #{adapter}")
        end
      end)
    end

  verification:
    - step: "Apply fix to target adapter"
    - step: "Run health check"
    - step: "Verify extraction works"
    - step: "Confirm no regression"
```

### 3.3 Learning Events

```yaml
learning_events:
  html_change_learned:
    description: "New HTML structure pattern learned"
    action: |
      # Store new selector in pattern database
      store_selector_pattern(adapter, new_selector)
      # Update similarity group patterns
      update_group_patterns(adapter.group, new_selector)

  error_pattern_learned:
    description: "New error response pattern identified"
    action: |
      # Add to error pattern library
      add_error_pattern(adapter, error_pattern)
      # Propagate to similar adapters
      propagate_to_similar(adapter, :error_pattern, error_pattern)

  rate_limit_learned:
    description: "Rate limit parameters updated"
    action: |
      # Update rate limiter configuration
      update_rate_limit(adapter, new_params)
      # Notify group adapters
      notify_group(:rate_limit_change, adapter.group, new_params)
```

---

## 4. Cross-Adapter Health Monitoring

### 4.1 Unified Health Dashboard

```yaml
health_monitoring:
  metrics_collected:
    - name: "response_time_ms"
      aggregation: "avg"
      alert_threshold: 5000

    - name: "success_rate"
      aggregation: "percentage"
      alert_threshold: 0.9

    - name: "rate_limit_hits"
      aggregation: "count"
      alert_threshold: 10

    - name: "parse_errors"
      aggregation: "count"
      alert_threshold: 5

    - name: "circuit_breaker_opens"
      aggregation: "count"
      alert_threshold: 1

  health_score_calculation: |
    def calculate_health_score(adapter_metrics) do
      weights = %{
        response_time: 0.2,
        success_rate: 0.3,
        rate_limits: 0.2,
        parse_errors: 0.2,
        circuit_breaker: 0.1
      }

      scores = %{
        response_time: normalize_response_time(adapter_metrics.response_time_ms),
        success_rate: adapter_metrics.success_rate,
        rate_limits: 1.0 - min(adapter_metrics.rate_limit_hits / 20, 1.0),
        parse_errors: 1.0 - min(adapter_metrics.parse_errors / 10, 1.0),
        circuit_breaker: if(adapter_metrics.circuit_breaker_opens > 0, do: 0.0, else: 1.0)
      }

      Enum.reduce(weights, 0.0, fn {key, weight}, acc ->
        acc + (Map.get(scores, key, 0.0) * weight)
      end)
    end
```

### 4.2 Health Check Implementation

```yaml
health_check:
  schedule: "*/5 * * * *"  # Every 5 minutes

  checks:
    - name: "connectivity"
      description: "Check if source URL is reachable"
      implementation: |
        def check_connectivity(adapter) do
          case Req.get(adapter.base_url, receive_timeout: 10_000) do
            {:ok, %{status: status}} when status in 200..399 -> :healthy
            {:ok, %{status: status}} -> {:degraded, "HTTP #{status}"}
            {:error, reason} -> {:unhealthy, reason}
          end
        end

    - name: "authentication"
      description: "Verify session/auth is working"
      implementation: |
        def check_authentication(adapter) do
          case adapter.ensure_session() do
            {:ok, _session} -> :healthy
            {:error, reason} -> {:unhealthy, reason}
          end
        end

    - name: "parsing"
      description: "Verify data extraction works"
      implementation: |
        def check_parsing(adapter) do
          test_query = adapter.test_query || "12345678"
          case adapter.search(test_query, limit: 1) do
            {:ok, results} when results != [] -> :healthy
            {:ok, []} -> {:degraded, "No results for test query"}
            {:error, reason} -> {:unhealthy, reason}
          end
        end
```

### 4.3 Aggregate Health Report

```yaml
aggregate_health:
  report_format:
    domain: "czech_legal"
    timestamp: "{iso8601}"
    overall_health: "{healthy|degraded|unhealthy}"
    health_score: "{0.0-1.0}"

    adapters:
      - id: "{adapter_id}"
        health: "{status}"
        score: "{0.0-1.0}"
        last_check: "{iso8601}"
        issues: ["{issue_list}"]

    drift_status:
      active_drifts: "{count}"
      adapters_affected: ["{adapter_ids}"]

    propagation_status:
      pending_fixes: "{count}"
      last_propagation: "{iso8601}"

  broadcast:
    topic: "mycelial:czech_legal:health"
    interval: "1_minute"
```

---

## 5. Mycelial Signal Protocol

### 5.1 Signal Definitions

```yaml
signals:
  drift_detected:
    type: "alert"
    strength: "strong"
    payload:
      adapter_id: "string"
      drift_type: "enum[html_structure|data_format|response_pattern|rate_limit]"
      confidence: "float"
      detected_at: "datetime"
      details: "map"
    propagation:
      - target: "similar_adapters"
        action: "increase_monitoring"
      - target: "domain_coordinator"
        action: "log_and_track"

  fix_propagated:
    type: "info"
    strength: "moderate"
    payload:
      source_adapter: "string"
      target_adapter: "string"
      fix_type: "string"
      applied_at: "datetime"
      success: "boolean"
    propagation:
      - target: "domain_coordinator"
        action: "record_propagation"

  health_degraded:
    type: "warning"
    strength: "strong"
    payload:
      adapter_id: "string"
      health_score: "float"
      issues: "list"
      degraded_since: "datetime"
    propagation:
      - target: "all_domain_adapters"
        action: "prepare_fallback"
      - target: "domain_coordinator"
        action: "alert_operators"

  adapter_recovered:
    type: "info"
    strength: "moderate"
    payload:
      adapter_id: "string"
      recovery_time_seconds: "integer"
      new_health_score: "float"
    propagation:
      - target: "domain_coordinator"
        action: "resume_normal_operations"
```

### 5.2 Signal Handlers

```yaml
signal_handlers:
  on_drift_detected: |
    def handle_drift_detected(signal) do
      adapter = signal.payload.adapter_id
      drift_type = signal.payload.drift_type

      # 1. Log the drift
      Logger.warning("Drift detected: #{adapter} - #{drift_type}")

      # 2. Increase monitoring for similar adapters
      similar_adapters = get_similar_adapters(adapter)
      Enum.each(similar_adapters, fn a ->
        increase_check_frequency(a, :double)
      end)

      # 3. Check if this drift affects other adapters
      if drift_type in [:html_structure_change, :data_format_change] do
        check_adapters_for_drift(similar_adapters)
      end

      # 4. Track in mycelial memory
      record_drift_event(adapter, drift_type, signal.payload)
    end

  on_fix_propagated: |
    def handle_fix_propagated(signal) do
      source = signal.payload.source_adapter
      target = signal.payload.target_adapter

      # Verify fix worked on target
      case verify_adapter_health(target) do
        :healthy ->
          Logger.info("Fix propagation successful: #{source} -> #{target}")
          record_successful_propagation(source, target)

        status ->
          Logger.warning("Fix propagation verification failed: #{target} - #{status}")
          rollback_fix(target)
      end
    end

  on_health_degraded: |
    def handle_health_degraded(signal) do
      adapter = signal.payload.adapter_id

      # 1. Activate fallback strategies
      activate_fallback_for(adapter)

      # 2. Redistribute load to healthy adapters
      redistribute_load(adapter, get_healthy_adapters())

      # 3. Start recovery monitoring
      start_recovery_monitor(adapter)
    end
```

---

## 6. Integration with Domain Layer

### 6.1 CzechLegal Domain Integration

```yaml
domain_integration:
  module: "PrismaticOsintSources.Domains.CzechLegal"

  mycelial_hooks:
    before_query:
      - check_adapter_health
      - select_optimal_adapter

    after_query:
      - record_query_metrics
      - check_for_drift_indicators

    on_error:
      - record_error_pattern
      - check_circuit_breaker
      - attempt_fallback

  fallback_strategy: |
    def select_fallback_adapter(failed_adapter, query_type) do
      # Get healthy adapters for same data type
      alternatives = get_alternatives(failed_adapter.data_type)
        |> Enum.filter(&healthy?/1)
        |> Enum.sort_by(&(-&1.health_score))

      case alternatives do
        [best | _] -> {:ok, best}
        [] -> {:error, :no_healthy_alternatives}
      end
    end
```

### 6.2 Mycelial Coordinator

```yaml
coordinator:
  module: "PrismaticOsintSources.Mycelial.CzechLegalCoordinator"

  responsibilities:
    - Aggregate health across all Czech legal adapters
    - Coordinate drift detection and response
    - Manage fix propagation across adapters
    - Emit domain-level mycelial signals
    - Maintain adapter similarity mappings
    - Track learning events and patterns

  state:
    adapters: "map of adapter_id => adapter_state"
    drift_events: "list of recent drift events"
    propagation_history: "list of fix propagations"
    health_timeline: "time series of health scores"
    learned_patterns: "pattern database"

  api:
    - "get_domain_health/0"
    - "get_adapter_status/1"
    - "propagate_fix/3"
    - "record_drift/2"
    - "get_similar_adapters/1"
    - "apply_learned_pattern/2"
```

---

## 7. Usage Examples

### 7.1 Check Domain Health

```elixir
# Get aggregate health for all Czech legal adapters
{:ok, health} = CzechLegalCoordinator.get_domain_health()

# Output:
%{
  domain: "czech_legal",
  overall_health: :healthy,
  health_score: 0.94,
  adapters: %{
    ares: %{health: :healthy, score: 0.98},
    isir: %{health: :healthy, score: 0.95},
    justice: %{health: :degraded, score: 0.82, issues: ["slow_response"]},
    court_cases: %{health: :healthy, score: 0.91},
    executors: %{health: :healthy, score: 0.97},
    cnb: %{health: :healthy, score: 0.99},
    hlidac_statu: %{health: :healthy, score: 0.93},
    rejstrik_firem: %{health: :healthy, score: 0.89}
  },
  drift_status: %{active_drifts: 0},
  last_updated: ~U[2025-12-18 10:30:00Z]
}
```

### 7.2 Handle Drift Detection

```elixir
# Subscribe to drift signals
Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:czech_legal:drift")

# Handle incoming drift signal
def handle_info({:drift_detected, payload}, state) do
  Logger.warning("Drift detected in #{payload.adapter_id}")

  # Automatically check similar adapters
  similar = CzechLegalCoordinator.get_similar_adapters(payload.adapter_id)
  Enum.each(similar, &check_for_drift/1)

  {:noreply, state}
end
```

### 7.3 Propagate Fix Across Adapters

```elixir
# When a fix is found for one adapter, propagate to similar ones
CzechLegalCoordinator.propagate_fix(
  :justice,
  :selector_update,
  %{
    old_selector: ".nazev",
    new_selector: ".nazev-subjektu, h1.company-name"
  }
)

# This will:
# 1. Update the selector in justice adapter
# 2. Check if commercial_register, isir, court_cases need same fix
# 3. Apply fix where applicable
# 4. Emit :fix_propagated signals
# 5. Verify health of updated adapters
```

---

## 8. Maintenance and Evolution

### 8.1 Pattern Updates

This pattern file should be updated when: - New Czech legal adapter is added - Adapter similarity
groups change - Drift detection algorithms improve - New health metrics are identified -
Cross-adapter learning patterns emerge

### 8.2 Related Patterns

- `garden-patterns.library.md` - GenServer patterns used in adapters -
`cache-intelligence.pattern.md` - ETS caching patterns - `epistemic-safeguards.pattern.md` - Data
validation patterns

### 8.3 Changelog

| Version | Date | Changes | |---------|------|---------| | 1.0.0 | 2025-12-18 | Initial pattern
definition |

---

**Pattern Author**: Claude (Anthropic AI) **Pattern Type**: Mycelial Network Integration **Domain**:
Czech Legal OSINT **Status**: Active

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
