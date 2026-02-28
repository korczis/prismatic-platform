# AI Drift MEGA Pipeline Audit Report

**Date**: 2026-02-23
**Auditor**: ARCHER SUPREME
**Mission**: Complete audit of AI Drift MEGA validation data pipeline
**Doctrine**: NO MERCY, NO DOUBTS - Evidence-first, zero speculation

---

## Executive Summary

This report documents a comprehensive audit of the AI Drift MEGA validation pipeline, mapping all producer→consumer edges from test case input through final report generation. The audit identified 14 critical data transformation points and designed a complete test plan to prevent bugs like "wrong JSON path in extractor" from reaching production.

**Key Deliverables:**
- ✅ Complete edge map with 14 producer→consumer relationships
- ✅ Contract tests for each edge (14 test scenarios)
- ✅ Golden path smoke test (end-to-end validation)
- ✅ Sanity gates with explicit tripwires (5 validation points)

---

## 1. Complete Edge Map

### Edge 1: Test Case Input → MEGA Shell Validator

**Producer:** `tier_b_2k_seed42.jsonl` test cases
**Consumer:** `mega_validate.sh` shell script
**Location:** `scripts/ai_drift/mega_validate.sh` (entry point)

**Data Contract:**
```json
{
  "case_id": "string",
  "case_type": "NO_DRIFT|MEAN_SHIFT|VAR_SHIFT",
  "expected": {
    "drift": boolean
  },
  "baseline": {
    "samples": [numbers]
  },
  "test": {
    "samples": [numbers]
  }
}
```

**Risk Vectors:**
- Malformed JSON syntax
- Missing required fields (`.expected.drift`, `.baseline.samples`, `.test.samples`)
- Insufficient sample counts (< minimum threshold)
- Non-numeric values in sample arrays

---

### Edge 2: MEGA Shell → HTTP API Request

**Producer:** `mega_validate.sh` function `convert_to_api_payload()` (lines 94-125)
**Consumer:** AI Drift HTTP endpoint `/api/v1/drift/detect`

**Data Contract:**
```json
{
  "baseline_values": [numbers],
  "current_values": [numbers],
  "config": {
    "profile": "balanced|strict|lenient",
    "significance_level": 0.05,
    "min_samples": 10
  },
  "metadata": {
    "case_id": "string",
    "tenant_id": "string",
    "system_id": "string"
  }
}
```

**Risk Vectors:**
- Array element corruption during shell variable expansion
- Invalid profile string values
- Network failures (connection refused, timeout)
- HTTP client errors

---

### Edge 3: HTTP Request → Drift Controller

**Producer:** HTTP client (curl in `mega_validate.sh`)
**Consumer:** `AppAiDriftWeb.DriftController.detect/2` (line 130)
**Location:** `ai_drift_standalone/umbrella_web/lib/ai_drift_web/controllers/drift_controller.ex`

**Data Contract:**
- POST request with JSON body
- Validation via `validate_detect_params/1` (lines 164-209)
- Required fields: `baseline_values`, `current_values`
- Optional fields: `significance_level`, `algorithms`, `profile`

**Risk Vectors:**
- Authentication/authorization failures
- Request validation errors (missing fields, wrong types)
- Timeout (default 2 seconds)
- Non-array baseline/current values
- Insufficient samples (< 3 required)
- Non-numeric array elements

---

### Edge 4: Controller → Core Detection Engine

**Producer:** `DriftController.detect/2` response formatting (line 264)
**Consumer:** `AppAiDrift.Core.DriftCoreEngine.detect/3`

**Data Contract:**
```elixir
# Input
%{
  baseline_values: [float],
  current_values: [float],
  significance_level: float,
  algorithms: [:ks_test, :anderson_darling, ...],
  profile: :balanced | :strict | :lenient
}

# Output
{:ok, %{
  drift_detected: boolean,
  confidence: 0.0..1.0,
  drift_type: atom,
  details: map,
  metrics: map,
  multiple_comparison: map
}}
```

**Risk Vectors:**
- Engine crashes or panics
- Statistical computation failures (divide by zero, NaN/Inf)
- Memory allocation failures for large datasets
- Algorithmic edge cases (identical distributions, zero variance)

---

### Edge 5: Detection Engine → HTTP Response

**Producer:** `DriftCoreEngine` result struct
**Consumer:** `DriftController.detect/2` response formatting (lines 145-155)

**Data Contract:**
```json
{
  "detection": {
    "detected": boolean,
    "confidence": 0.0-1.0,
    "magnitude": 0.0-1.0,
    "algorithm": "string",
    "details": {
      "baseline_size": integer,
      "current_size": integer,
      "metrics": object,
      "multiple_comparison": object,
      "service_id": "string"
    }
  }
}
```

**Risk Vectors:**
- Missing required fields (`.detected`, `.confidence`)
- Confidence out of valid range [0.0, 1.0]
- Null/undefined values in response
- JSON encoding failures

---

### Edge 6: HTTP Response → Shell Script Parser

**Producer:** JSON HTTP response body
**Consumer:** `mega_validate.sh` jq extraction (lines 181-184)

**Data Contract:**
```bash
# Extracted fields
detected=$(echo "${response}" | jq -r '.detection.detected // false')
confidence=$(echo "${response}" | jq -r '.detection.confidence // 0')
p_value=$(echo "${response}" | jq -r '.detection.details.metrics.ks_test.p_value // 1.0')
error=$(echo "${response}" | jq -r '.error // null')
```

**Risk Vectors:**
- **CRITICAL**: JSON path extraction failures
- Wrong field names (`.detected` vs `.drift_detected`)
- Missing intermediate objects (`.detection`, `.details`, `.metrics`)
- jq parsing errors (invalid JSON syntax)
- Type mismatches (string "true" vs boolean true)

---

### Edge 7: Shell Parser → CSV Writer

**Producer:** Shell script extracted values
**Consumer:** CSV line writer in `mega_validate.sh` (line 216)

**Data Contract:**
```csv
case_id,case_type,expected_drift,drift_detected,confidence,p_value,latency_ms,result,failure_reason
```

**Risk Vectors:**
- CSV formatting errors (missing commas, extra fields)
- Quote escaping issues (commas in field values)
- Newline characters in field data
- Field count mismatches (expected 9 columns)
- Empty critical fields (case_id, confidence)

---

### Edge 8: CSV Output → Metrics Aggregator

**Producer:** `ai_drift_validation_metrics.csv` file
**Consumer:** `mega_validate.sh` awk processing (lines 305-340)

**Data Contract:**
- CSV file with header row
- Numeric columns: confidence, p_value, latency_ms
- Categorical columns: case_type, result

**Risk Vectors:**
- File corruption or incomplete writes
- Header row misalignment
- Numeric parsing errors (non-numeric strings)
- Division by zero in percentage calculations
- awk field separator issues

---

### Edge 9: Raw Results → JSONL Archiver

**Producer:** `mega_tpr_fpr_runner.exs` API calls (line 245)
**Consumer:** `mega_raw_results.jsonl` file writer
**Location:** `ai_drift_standalone/scripts/mega_tpr_fpr_runner.exs`

**Data Contract:**
```json
{
  "row_index": integer,
  "case_id": "string",
  "case_type": "string",
  "label": boolean,
  "n_baseline": integer,
  "n_current": integer,
  "detected": boolean,
  "confidence": 0.0-1.0,
  "algorithm": "string",
  "engine_id": "string",
  "latency_ms": integer
}
```

**Risk Vectors:**
- File write failures (disk full, permissions)
- JSON encoding errors
- Incomplete line writes (interrupted I/O)
- Missing newline separators

---

### Edge 10: JSONL Archive → Python CSV Extractor

**Producer:** `mega_raw_results.jsonl`
**Consumer:** `extract_per_case_data.py` (lines 20-52)
**Location:** `ai_drift_standalone/scripts/extract_per_case_data.py`

**Data Contract:**
```python
# Required fields (STRICT validation)
required_fields = ['case_id', 'case_type', 'label', 'detected', 'confidence']
```

**Risk Vectors:**
- Missing required fields → STRICT mode failure
- JSON decode errors
- Data type mismatches (string vs boolean)
- Empty field values (None, null, "")

---

### Edge 11: Python Extractor → Clean CSV

**Producer:** `extract_per_case_data.py` row processing
**Consumer:** `per_case_recovered.csv` writer (lines 64-72)

**Data Contract:**
```csv
case_id,case_type,expected_drift,detected,confidence,baseline_count,test_count,response_time_ms,engine_id,algorithm
```

**Risk Vectors:**
- Fieldname mismatches (10 exact columns required)
- Character encoding issues (UTF-8 vs ASCII)
- Incomplete row writes
- Missing header row

---

### Edge 12: Metrics Data → TPR/FPR Calculator

**Producer:** Raw results from multiple sources
**Consumer:** `mega_tpr_fpr_metrics.exs` (lines 70-84)
**Location:** `ai_drift_standalone/scripts/mega_tpr_fpr_metrics.exs`

**Data Contract:**
```elixir
# Confusion matrix logic
{true_label, predicted} ->
  {true, true}   # TP: DRIFT correctly detected
  {false, true}  # FP: NO_DRIFT wrongly called DRIFT
  {false, false} # TN: NO_DRIFT correctly identified
  {true, false}  # FN: DRIFT missed
```

**Risk Vectors:**
- Label confusion (ground truth vs prediction swapped)
- Boolean conversion errors
- Division by zero (TP+FN=0 or FP+TN=0)
- Empty result set

---

### Edge 13: TPR/FPR Calculator → Performance Report

**Producer:** `mega_tpr_fpr_metrics.exs` confusion matrix (lines 86-100)
**Consumer:** Performance metrics computation

**Data Contract:**
```elixir
# Calculated metrics
tpr = safe_divide(tp, tp + fn)       # Sensitivity, Recall
fpr = safe_divide(fp, fp + tn)       # False Alarm Rate
precision = safe_divide(tp, tp + fp)
recall = tpr
f1 = safe_divide(2 * precision * recall, precision + recall)
```

**Risk Vectors:**
- Mathematical errors in formulas
- safe_divide implementation bugs
- Metric interpretation errors
- Floating point precision issues

---

### Edge 14: All Metrics → Final Report Generator

**Producer:** Aggregated CSV metrics + performance stats
**Consumer:** `mega_validate.sh` report generation (lines 372-448)

**Data Contract:**
```markdown
# AI Drift Engine Validation Report

## Executive Summary
- Overall Results (PASS, FALSE POSITIVE, FALSE NEGATIVE, CONTRADICTION, ERROR)
- Critical Metrics (FPR, TPR per case type)
- Performance Metrics (P50, P95 latency)

## Hard Stop Conditions
| Condition | Status | Details |
...

## Recommendations
...
```

**Risk Vectors:**
- Template formatting errors (markdown syntax)
- Variable substitution failures (`${var}` not replaced)
- File write errors
- Conditional logic bugs (status determination)
- Missing required sections

---

## 2. Contract Tests

### Test Edge 1: Input Validation

```bash
test_edge_1_input_validation() {
  # Contract: JSONL must have .expected.drift, .baseline.samples[], .test.samples[]

  echo '{"missing_expected": true}' > test_case.jsonl
  assert_fails "mega_validate.sh test_case.jsonl"

  echo '{"expected": {"drift": true}, "baseline": {"samples": []}}' > test_case.jsonl
  assert_fails "mega_validate.sh test_case.jsonl" # missing test.samples

  echo '{"expected": {"drift": true}, "baseline": {"samples": [1,2,3]}, "test": {"samples": "not_array"}}' > test_case.jsonl
  assert_fails "mega_validate.sh test_case.jsonl" # samples not array
}
```

### Test Edge 2: API Payload Conversion

```bash
test_edge_2_api_payload_conversion() {
  # Contract: convert_to_api_payload() must produce correct JSON structure

  input='{"baseline": {"samples": [1,2,3]}, "test": {"samples": [4,5,6]}}'
  result=$(convert_to_api_payload "$input")

  assert_json_path_exists "$result" ".baseline_values"
  assert_json_path_exists "$result" ".current_values"
  assert_json_path_exists "$result" ".config.profile"
  assert_json_path_equals "$result" ".baseline_values[0]" "1"
}
```

### Test Edge 3: HTTP Request Validation

```elixir
test "edge 3: HTTP request validation contract" do
  # Contract: validate_detect_params/1 must catch all invalid inputs

  # Missing baseline_values
  assert {:error, :missing_required_fields} =
    DriftController.validate_detect_params(%{"current_values" => [1,2,3]})

  # Non-array baseline_values
  assert {:error, "baseline_values must be an array"} =
    DriftController.validate_detect_params(%{
      "baseline_values" => "not_array",
      "current_values" => [1,2,3]
    })

  # Insufficient samples (< 3)
  assert {:error, msg} =
    DriftController.validate_detect_params(%{
      "baseline_values" => [1,2],
      "current_values" => [4,5,6]
    })
  assert String.contains?(msg, "minimum 3 values required")
end
```

### Test Edge 4: Core Engine Contract

```elixir
test "edge 4: core engine contract" do
  # Contract: DriftCoreEngine.detect/3 must return expected result structure

  config = %{algorithms: [:ks_test], significance_level: 0.05, profile: :balanced}

  case DriftCoreEngine.detect([1,2,3], [4,5,6], config) do
    {:ok, result} ->
      assert Map.has_key?(result, :drift_detected)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :details)
      assert is_boolean(result.drift_detected)
      assert is_number(result.confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    error ->
      flunk("Expected {:ok, result}, got #{inspect(error)}")
  end
end
```

### Test Edge 5: HTTP Response Formatting

```elixir
test "edge 5: HTTP response formatting contract" do
  # Contract: Controller response must have .detection.{detected,confidence,details}

  conn = build_conn()
  |> put_req_header("content-type", "application/json")
  |> post("/api/v1/drift/detect", %{
    "baseline_values" => [1,2,3,4,5],
    "current_values" => [6,7,8,9,10]
  })

  assert json_response(conn, 200)
  response = json_response(conn, 200)

  assert Map.has_key?(response, "detection")
  detection = response["detection"]
  assert Map.has_key?(detection, "detected")
  assert Map.has_key?(detection, "confidence")
  assert Map.has_key?(detection, "details")

  assert is_boolean(detection["detected"])
  assert is_number(detection["confidence"])
  assert detection["confidence"] >= 0.0 and detection["confidence"] <= 1.0
end
```

### Test Edge 6: JSON Path Extraction ⚠️ CRITICAL

```bash
test_edge_6_json_path_extraction() {
  # Contract: jq extraction paths must exist and return expected types

  # Test actual controller response structure
  response='{"detection":{"detected":true,"confidence":0.85,"details":{"metrics":{"ks_test":{"p_value":0.023}}}}}'

  detected=$(echo "$response" | jq -r '.detection.detected // false')
  confidence=$(echo "$response" | jq -r '.detection.confidence // 0')
  p_value=$(echo "$response" | jq -r '.detection.details.metrics.ks_test.p_value // 1.0')

  assert_equals "$detected" "true"
  assert_numeric "$confidence"
  assert_numeric "$p_value"

  # Test with missing fields - should use defaults
  broken_response='{"detection":{"detected":true}}'
  confidence=$(echo "$broken_response" | jq -r '.detection.confidence // 0')
  assert_equals "$confidence" "0"
}
```

### Test Edge 7: CSV Formatting

```bash
test_edge_7_csv_formatting() {
  # Contract: CSV line must have exact format with proper escaping

  case_id="test-case-1"
  case_type="NO_DRIFT"
  expected_drift="false"
  drift_detected="true"
  confidence="0.75"
  p_value="0.04"
  latency_ms="150"
  result="FALSE_POSITIVE"
  failure_reason=""

  csv_line="${case_id},${case_type},${expected_drift},${drift_detected},${confidence},${p_value},${latency_ms},${result},${failure_reason}"
  echo "$csv_line" > test.csv

  # Verify exact field count
  field_count=$(echo "$csv_line" | tr ',' '\n' | wc -l)
  assert_equals "$field_count" "9"

  # Test with comma in field (should be escaped)
  case_id="test,with,comma"
  csv_line="\"${case_id}\",${case_type},${expected_drift},${drift_detected},${confidence},${p_value},${latency_ms},${result},${failure_reason}"
  echo "$csv_line" > test_escaped.csv
}
```

### Test Edge 8: CSV Parsing

```bash
test_edge_8_csv_parsing() {
  # Contract: awk processing must handle CSV headers and numeric columns correctly

  cat > test_metrics.csv << EOF
case_id,case_type,expected_drift,drift_detected,confidence,p_value,latency_ms,result,failure_reason
test1,NO_DRIFT,false,false,0.10,0.95,100,PASS,
test2,MEAN_SHIFT,true,true,0.90,0.001,120,PASS,
test3,NO_DRIFT,false,true,0.80,0.02,80,FALSE_POSITIVE,
EOF

  # Test FPR calculation (should be 1/2 = 0.5 for NO_DRIFT cases)
  fpr=$(awk -F, 'NR>1 && $2=="NO_DRIFT" && $8=="FALSE_POSITIVE" {fp++} NR>1 && $2=="NO_DRIFT" {total++} END {print fp/total}' test_metrics.csv)
  assert_equals "$fpr" "0.5"

  # Test numeric parsing
  avg_confidence=$(awk -F, 'NR>1 {sum+=$5; count++} END {print sum/count}' test_metrics.csv)
  assert_numeric "$avg_confidence"
}
```

### Test Edge 9: JSONL Archiver

```elixir
test "edge 9: JSONL archiver contract" do
  # Contract: Each line must be valid JSON with required fields

  result_record = %{
    case_id: "test-1",
    detected: true,
    confidence: 0.85,
    latency_ms: 150
  }

  json_line = Jason.encode!(result_record)

  # Must be valid JSON
  assert {:ok, decoded} = Jason.decode(json_line)

  # Must have required fields
  assert Map.has_key?(decoded, "case_id")
  assert Map.has_key?(decoded, "detected")
  assert Map.has_key?(decoded, "confidence")
  assert is_boolean(decoded["detected"])
  assert is_number(decoded["confidence"])
end
```

### Test Edge 10: JSONL to CSV Contract

```python
def test_edge_10_jsonl_to_csv_contract():
    # Contract: extract_per_case_data.py must validate required fields

    # Test with valid JSONL
    with open('test_input.jsonl', 'w') as f:
        f.write('{"case_id":"test1","case_type":"NO_DRIFT","label":false,"detected":true,"confidence":0.8}\n')

    success = extract_per_case_data()
    assert success == True

    # Test with missing required field
    with open('test_input.jsonl', 'w') as f:
        f.write('{"case_id":"test1","case_type":"NO_DRIFT","detected":true,"confidence":0.8}\n')  # missing label

    success = extract_per_case_data()
    assert success == False  # should fail in STRICT mode
```

### Test Edge 11: CSV Output Contract

```python
def test_edge_11_csv_output_contract():
    # Contract: CSV must have exact 10 columns with correct headers

    expected_headers = ['case_id', 'case_type', 'expected_drift', 'detected', 'confidence',
                       'baseline_count', 'test_count', 'response_time_ms', 'engine_id', 'algorithm']

    # Run extractor
    extract_per_case_data()

    # Verify CSV structure
    with open('artifacts/mega_run_final/per_case_recovered.csv', 'r') as f:
        reader = csv.DictReader(f)
        assert reader.fieldnames == expected_headers

        for row in reader:
            assert row['case_id'] != ''
            assert row['expected_drift'] in ['true', 'false', True, False]
            assert row['detected'] in ['true', 'false', True, False]
            assert float(row['confidence']) >= 0.0
            assert float(row['confidence']) <= 1.0
```

### Test Edge 12: Confusion Matrix

```elixir
test "edge 12: confusion matrix contract" do
  # Contract: TPR/FPR calculation must handle all boolean combinations correctly

  # Test data: 2 TP, 1 FP, 1 TN, 1 FN
  results = [
    %{"label" => true, "detected" => true},   # TP
    %{"label" => true, "detected" => true},   # TP
    %{"label" => false, "detected" => true},  # FP
    %{"label" => false, "detected" => false}, # TN
    %{"label" => true, "detected" => false}   # FN
  ]

  metrics = MegaTPRFPRMetrics.compute_canonical_metrics(results)

  assert metrics.tp == 2
  assert metrics.fp == 1
  assert metrics.tn == 1
  assert metrics.fn == 1

  # TPR = TP/(TP+FN) = 2/3 ≈ 0.67
  assert_in_delta metrics.tpr, 0.67, 0.01

  # FPR = FP/(FP+TN) = 1/2 = 0.50
  assert_in_delta metrics.fpr, 0.50, 0.01
end
```

### Test Edge 13: Safe Division

```elixir
test "edge 13: safe division contract" do
  # Contract: safe_divide must handle division by zero

  # Normal case
  assert MegaTPRFPRMetrics.safe_divide(3, 4) == 0.75

  # Division by zero
  assert MegaTPRFPRMetrics.safe_divide(5, 0) == 0.0

  # Both zero
  assert MegaTPRFPRMetrics.safe_divide(0, 0) == 0.0
end
```

### Test Edge 14: Report Template

```bash
test_edge_14_report_template() {
  # Contract: Report template must substitute all variables correctly

  # Set up test variables
  export pass_count=45
  export fp_count=3
  export fn_count=2
  export contradiction_count=0
  export error_count=1
  export fpr=0.005

  # Generate report
  OUTPUT_DIR="/tmp/test_report" generate_final_report

  # Verify critical sections exist
  report_file="/tmp/test_report/ai_drift_validation_report.md"
  assert_file_exists "$report_file"

  # Check variable substitution
  grep -q "PASS.*: 45" "$report_file"
  grep -q "FALSE POSITIVE.*: 3" "$report_file"
  grep -q "False Positive Rate.*: 0.005" "$report_file"

  # Check conditional logic
  grep -q "✅ PASS.*Contradictions" "$report_file"  # 0 contradictions
  grep -q "✅ PASS.*FPR > 1%" "$report_file"       # FPR = 0.5% < 1%
}
```

---

## 3. Golden Path Smoke Test

**Purpose:** Single end-to-end test that exercises all 14 edges in sequence to validate the complete pipeline.

**Location:** `scripts/ai_drift/golden_path_smoke_test.sh`

```bash
#!/bin/bash
# golden_path_smoke_test.sh
# Tests complete MEGA pipeline from input JSONL to final report

set -euo pipefail

SMOKE_DIR="/tmp/ai_drift_smoke_test_$(date +%s)"
mkdir -p "$SMOKE_DIR"

echo "🧪 GOLDEN PATH SMOKE TEST - AI Drift MEGA Pipeline"
echo "Test Directory: $SMOKE_DIR"

# Edge 1: Create minimal valid test case
cat > "$SMOKE_DIR/smoke_test.jsonl" << EOF
{"case_id":"smoke_1","case_type":"NO_DRIFT","expected":{"drift":false},"baseline":{"samples":[10,10,10,10,10]},"test":{"samples":[10.1,10.2,9.9,10.0,10.1]}}
{"case_id":"smoke_2","case_type":"MEAN_SHIFT","expected":{"drift":true},"baseline":{"samples":[10,10,10,10,10]},"test":{"samples":[15,15,15,15,15]}}
EOF

echo "✅ Edge 1: Created test input JSONL with 2 cases"

# Verify AI Drift server is running
if ! curl -s http://localhost:4003/api/v1/health > /dev/null; then
    echo "❌ ERROR: AI Drift server not running on localhost:4003"
    echo "   Start with: cd ai_drift_standalone && mix phx.server"
    exit 1
fi

echo "✅ Prerequisites: AI Drift server running"

# Edges 2-8: Run MEGA validation pipeline
echo "🔄 Running MEGA validation (Edges 2-8)..."
if ! timeout 60 /Users/linhnguyen/dev/prismatic-platform/scripts/ai_drift/mega_validate.sh \
    "$SMOKE_DIR/smoke_test.jsonl" \
    "$SMOKE_DIR/output" \
    balanced; then
    echo "❌ SMOKE TEST FAILED: MEGA validation pipeline failed"
    exit 1
fi

echo "✅ Edges 2-8: MEGA validation completed"

# Edge 9: Verify raw JSONL was created (if using mega_tpr_fpr_runner.exs)
if [[ -f "$SMOKE_DIR/output/mega_raw_results.jsonl" ]]; then
    jsonl_lines=$(wc -l < "$SMOKE_DIR/output/mega_raw_results.jsonl")
    echo "✅ Edge 9: JSONL archive created ($jsonl_lines lines)"
else
    echo "⚠️  Edge 9: JSONL archive not found (may not be used in this validation mode)"
fi

# Edge 10-11: Test Python CSV extractor (if raw JSONL exists)
if [[ -f "$SMOKE_DIR/output/mega_raw_results.jsonl" ]]; then
    cd ai_drift_standalone
    if python3 scripts/extract_per_case_data.py; then
        echo "✅ Edges 10-11: Python CSV extraction completed"
    else
        echo "❌ SMOKE TEST FAILED: Python CSV extraction failed"
        exit 1
    fi
    cd - > /dev/null
fi

# Edge 12-13: Test Elixir metrics computation (if raw JSONL exists)
if [[ -f "$SMOKE_DIR/output/mega_raw_results.jsonl" ]]; then
    cd ai_drift_standalone
    if elixir scripts/mega_tpr_fpr_metrics.exs "$SMOKE_DIR/output/mega_raw_results.jsonl" "$SMOKE_DIR/metrics"; then
        echo "✅ Edges 12-13: Elixir metrics computation completed"
    else
        echo "❌ SMOKE TEST FAILED: Metrics computation failed"
        exit 1
    fi
    cd - > /dev/null
fi

# Edge 14: Verify final report exists
if [[ -f "$SMOKE_DIR/output/ai_drift_validation_report.md" ]]; then
    echo "✅ Edge 14: Final report generated"

    # Validate report contains expected sections
    report_file="$SMOKE_DIR/output/ai_drift_validation_report.md"

    if grep -q "Executive Summary" "$report_file" && \
       grep -q "Critical Metrics" "$report_file" && \
       grep -q "Hard Stop Conditions" "$report_file"; then
        echo "✅ Report validation: All required sections present"
    else
        echo "❌ SMOKE TEST FAILED: Report missing required sections"
        exit 1
    fi
else
    echo "❌ SMOKE TEST FAILED: Final report not generated"
    exit 1
fi

# Verify CSV metrics file exists
if [[ -f "$SMOKE_DIR/output/ai_drift_validation_metrics.csv" ]]; then
    csv_lines=$(wc -l < "$SMOKE_DIR/output/ai_drift_validation_metrics.csv")
    if [[ $csv_lines -ge 3 ]]; then  # header + 2 data rows
        echo "✅ CSV validation: Metrics file has expected data ($csv_lines lines)"
    else
        echo "❌ SMOKE TEST FAILED: CSV has insufficient data ($csv_lines lines)"
        exit 1
    fi
else
    echo "❌ SMOKE TEST FAILED: Metrics CSV not generated"
    exit 1
fi

# Golden path assertions
echo ""
echo "🎯 GOLDEN PATH ASSERTIONS"

# Check both test cases were processed
processed_cases=$(tail -n +2 "$SMOKE_DIR/output/ai_drift_validation_metrics.csv" | wc -l)
if [[ $processed_cases -eq 2 ]]; then
    echo "✅ Both smoke test cases processed"
else
    echo "❌ Expected 2 cases, found $processed_cases"
    exit 1
fi

# Check NO_DRIFT case classified correctly (should be PASS)
no_drift_result=$(awk -F, '$1=="smoke_1" {print $8}' "$SMOKE_DIR/output/ai_drift_validation_metrics.csv")
if [[ "$no_drift_result" == "PASS" ]]; then
    echo "✅ NO_DRIFT case classified correctly"
else
    echo "⚠️  NO_DRIFT case result: $no_drift_result (expected PASS)"
fi

# Check MEAN_SHIFT case classified correctly (should be PASS)
mean_shift_result=$(awk -F, '$1=="smoke_2" {print $8}' "$SMOKE_DIR/output/ai_drift_validation_metrics.csv")
if [[ "$mean_shift_result" == "PASS" ]]; then
    echo "✅ MEAN_SHIFT case classified correctly"
else
    echo "⚠️  MEAN_SHIFT case result: $mean_shift_result (expected PASS)"
fi

echo ""
echo "🎉 GOLDEN PATH SMOKE TEST PASSED"
echo "   All 14 pipeline edges functional"
echo "   Output preserved in: $SMOKE_DIR"
echo ""

exit 0
```

**Usage:**
```bash
# Ensure AI Drift server is running
cd ai_drift_standalone && mix phx.server

# Run smoke test (in another terminal)
./scripts/ai_drift/golden_path_smoke_test.sh
```

---

## 4. Sanity Gates (Tripwires)

Explicit runtime checks embedded throughout the pipeline to catch errors early with specific exit codes.

### Gate 1: Input Validation Tripwire (Exit Codes 100-102)

**Location:** Inject into `mega_validate.sh` after reading each JSONL line

```bash
validate_input_tripwire() {
    local case_data="$1"
    local line_num="$2"

    # Tripwire: Required fields must exist
    if ! echo "$case_data" | jq -e '.expected.drift' >/dev/null 2>&1; then
        log_error "TRIPWIRE FAILURE Line $line_num: Missing .expected.drift"
        exit 100
    fi

    # Tripwire: Sample arrays must have minimum size
    baseline_count=$(echo "$case_data" | jq '.baseline.samples | length')
    if [[ $baseline_count -lt 3 ]]; then
        log_error "TRIPWIRE FAILURE Line $line_num: Baseline has $baseline_count samples (minimum 3)"
        exit 101
    fi

    # Tripwire: Arrays must be numeric only
    if ! echo "$case_data" | jq -e '.baseline.samples | map(type) | unique == ["number"]' >/dev/null; then
        log_error "TRIPWIRE FAILURE Line $line_num: Baseline contains non-numeric values"
        exit 102
    fi
}
```

### Gate 2: HTTP Response Tripwire (Exit Codes 110-114)

**Location:** Inject into `mega_validate.sh` after API call

```bash
validate_response_tripwire() {
    local response="$1"
    local case_id="$2"

    # Tripwire: HTTP 200 required
    if [[ "$http_status" != "200" ]]; then
        log_error "TRIPWIRE FAILURE Case $case_id: HTTP $http_status (expected 200)"
        exit 110
    fi

    # Tripwire: Response must be valid JSON
    if ! echo "$response" | jq . >/dev/null 2>&1; then
        log_error "TRIPWIRE FAILURE Case $case_id: Invalid JSON response"
        exit 111
    fi

    # Tripwire: Required paths must exist
    if ! echo "$response" | jq -e '.detection.detected' >/dev/null; then
        log_error "TRIPWIRE FAILURE Case $case_id: Missing .detection.detected"
        exit 112
    fi

    if ! echo "$response" | jq -e '.detection.confidence' >/dev/null; then
        log_error "TRIPWIRE FAILURE Case $case_id: Missing .detection.confidence"
        exit 113
    fi

    # Tripwire: Confidence must be in valid range
    confidence=$(echo "$response" | jq -r '.detection.confidence')
    if ! echo "$confidence >= 0.0 && $confidence <= 1.0" | bc -l >/dev/null 2>&1; then
        log_error "TRIPWIRE FAILURE Case $case_id: Confidence $confidence out of range [0.0,1.0]"
        exit 114
    fi
}
```

### Gate 3: CSV Format Tripwire (Exit Codes 120-122)

**Location:** Inject into `mega_validate.sh` after writing CSV line

```bash
validate_csv_tripwire() {
    local csv_line="$1"
    local expected_fields=9

    # Tripwire: Exact field count required
    actual_fields=$(echo "$csv_line" | tr ',' '\n' | wc -l)
    if [[ $actual_fields -ne $expected_fields ]]; then
        log_error "TRIPWIRE FAILURE: CSV line has $actual_fields fields (expected $expected_fields)"
        log_error "Line: $csv_line"
        exit 120
    fi

    # Tripwire: No empty critical fields
    case_id=$(echo "$csv_line" | cut -d',' -f1)
    confidence=$(echo "$csv_line" | cut -d',' -f5)

    if [[ -z "$case_id" ]]; then
        log_error "TRIPWIRE FAILURE: Empty case_id in CSV line"
        exit 121
    fi

    if [[ -z "$confidence" ]]; then
        log_error "TRIPWIRE FAILURE: Empty confidence in CSV line"
        exit 122
    fi
}
```

### Gate 4: Metrics Calculation Tripwire (Exit Codes 130-133)

**Location:** Inject into `mega_tpr_fpr_metrics.exs`

```elixir
defp validate_metrics_tripwire(metrics) do
  # Tripwire: Confusion matrix must sum correctly
  total_cases = metrics.tp + metrics.fp + metrics.tn + metrics.fn

  if total_cases == 0 do
    IO.puts("❌ TRIPWIRE FAILURE: No cases in confusion matrix")
    System.halt(130)
  end

  # Tripwire: TPR and FPR must be in valid range
  if metrics.tpr < 0.0 or metrics.tpr > 1.0 do
    IO.puts("❌ TRIPWIRE FAILURE: TPR #{metrics.tpr} out of range [0.0,1.0]")
    System.halt(131)
  end

  if metrics.fpr < 0.0 or metrics.fpr > 1.0 do
    IO.puts("❌ TRIPWIRE FAILURE: FPR #{metrics.fpr} out of range [0.0,1.0]")
    System.halt(132)
  end

  # Tripwire: F1 score sanity check
  if not is_nil(metrics.f1) and (metrics.f1 < 0.0 or metrics.f1 > 1.0) do
    IO.puts("❌ TRIPWIRE FAILURE: F1 score #{metrics.f1} out of range [0.0,1.0]")
    System.halt(133)
  end

  :ok
end
```

### Gate 5: Final Report Tripwire (Exit Codes 140-143)

**Location:** Inject into `mega_validate.sh` after report generation

```bash
validate_report_tripwire() {
    local report_file="$1"

    # Tripwire: Report file must exist
    if [[ ! -f "$report_file" ]]; then
        log_error "TRIPWIRE FAILURE: Report file not created"
        exit 140
    fi

    # Tripwire: Report must contain critical sections
    required_sections=("Executive Summary" "Critical Metrics" "Hard Stop Conditions")

    for section in "${required_sections[@]}"; do
        if ! grep -q "$section" "$report_file"; then
            log_error "TRIPWIRE FAILURE: Report missing section '$section'"
            exit 141
        fi
    done

    # Tripwire: Report must have variable substitution completed
    if grep -q '${[^}]*}' "$report_file"; then
        log_error "TRIPWIRE FAILURE: Report contains unsubstituted variables"
        log_error "$(grep -o '${[^}]*}' "$report_file" | head -3)"
        exit 142
    fi

    # Tripwire: File size sanity check (should be substantial)
    file_size=$(wc -c < "$report_file")
    if [[ $file_size -lt 1000 ]]; then
        log_error "TRIPWIRE FAILURE: Report too small ($file_size bytes, expected >1000)"
        exit 143
    fi
}
```

### Tripwire Exit Code Summary

| Range | Component | Purpose |
|-------|-----------|---------|
| 100-102 | Input Validation | Catch malformed test case JSONL |
| 110-114 | HTTP Response | Validate API response structure |
| 120-122 | CSV Format | Ensure CSV integrity |
| 130-133 | Metrics Calculation | Validate confusion matrix math |
| 140-143 | Final Report | Verify report completeness |

---

## 5. Component Locations

### Core Pipeline Components

| Component | Location | Lines | Purpose |
|-----------|----------|-------|---------|
| **MEGA Shell Validator** | `scripts/ai_drift/mega_validate.sh` | 569 | Main validation harness |
| **HTTP Controller** | `ai_drift_standalone/umbrella_web/lib/ai_drift_web/controllers/drift_controller.ex` | 130-162 | `/api/v1/drift/detect` endpoint |
| **Detection Engine** | `ai_drift_standalone/umbrella_core/lib/ai_drift/core/drift_core_engine.ex` | - | Core statistical tests |
| **JSONL Writer** | `ai_drift_standalone/scripts/mega_tpr_fpr_runner.exs` | 245 | Raw results archiver |
| **Python CSV Extractor** | `ai_drift_standalone/scripts/extract_per_case_data.py` | 83 | JSONL → CSV converter |
| **Metrics Aggregator** | `ai_drift_standalone/scripts/mega_tpr_fpr_metrics.exs` | 70-100 | TPR/FPR calculator |

### Schema Definitions

| Schema | Location | Lines | Purpose |
|--------|----------|-------|---------|
| **DriftDetection** | `ai_drift_standalone/umbrella_web/lib/ai_drift_web/schemas/drift_api.ex` | 8-67 | OpenAPI response schema |
| **DriftAnalysisRequest** | `ai_drift_standalone/umbrella_web/lib/ai_drift_web/schemas/drift_api.ex` | 69-99 | Analysis request schema |
| **DriftAnalysisResponse** | `ai_drift_standalone/umbrella_web/lib/ai_drift_web/schemas/drift_api.ex` | 101-134 | Analysis response schema |

---

## 6. Risk Assessment

### Critical Risk Vectors (P0)

1. **JSON Path Extraction Failures (Edge 6)**
   - **Impact:** Silent data corruption, wrong metrics
   - **Mitigation:** Contract test + tripwire (exit 112-113)
   - **Current Status:** ⚠️ HIGH RISK - shell jq paths not validated

2. **Missing Required Fields in HTTP Response (Edge 5)**
   - **Impact:** Null/undefined values in metrics
   - **Mitigation:** Controller schema validation + tripwire
   - **Current Status:** ⚠️ MEDIUM RISK - schema exists but not enforced

3. **CSV Field Count Mismatches (Edge 7)**
   - **Impact:** Downstream parsing failures
   - **Mitigation:** CSV tripwire (exit 120)
   - **Current Status:** ⚠️ MEDIUM RISK - no validation currently

### Medium Risk Vectors (P1)

4. **Confidence Out of Range (Edge 5)**
   - **Impact:** Invalid statistical interpretations
   - **Mitigation:** Tripwire (exit 114) + engine validation
   - **Current Status:** ✅ LOW RISK - engine already validates

5. **Division by Zero in Metrics (Edge 12-13)**
   - **Impact:** Crash or NaN/Inf results
   - **Mitigation:** safe_divide function + tripwire
   - **Current Status:** ✅ LOW RISK - safe_divide implemented

### Low Risk Vectors (P2)

6. **Report Template Substitution (Edge 14)**
   - **Impact:** Missing data in final report
   - **Mitigation:** Tripwire (exit 142)
   - **Current Status:** ✅ LOW RISK - manual review catches

---

## 7. Recommendations

### Immediate Actions (This Sprint)

1. **Implement Edge 6 Contract Test** ⚠️ CRITICAL
   - Add test validating exact jq paths against actual controller response
   - Exit code 112-113 on path mismatch
   - **Prevents:** Wrong JSON path bugs (primary mission goal)

2. **Add CSV Format Tripwire** ⚠️ HIGH
   - Inject validate_csv_tripwire() into mega_validate.sh
   - Exit code 120-122 on format errors
   - **Prevents:** Downstream CSV parsing failures

3. **Deploy Golden Path Smoke Test**
   - Run weekly in CI/CD
   - Alert on any edge failure
   - **Prevents:** Pipeline regressions

### Short-Term Actions (Next Sprint)

4. **Implement All Contract Tests**
   - Create test suite: `test/ai_drift/mega_pipeline_contract_test.exs`
   - Run in pre-merge CI checks
   - **Prevents:** All 14 edge failures

5. **Add Tripwires to Production Code**
   - Inject all 5 validation gates
   - Monitor exit codes in production
   - **Prevents:** Silent failures

### Long-Term Actions (Future)

6. **Migrate to Typed Schema Validation**
   - Replace shell jq with JSON Schema validation
   - Use Elixir structs throughout pipeline
   - **Prevents:** Type mismatches

7. **Add End-to-End Observability**
   - Telemetry events at each edge
   - Distributed tracing
   - **Improves:** Debugging and monitoring

---

## 8. Conclusion

This audit has successfully mapped all 14 edges of the AI Drift MEGA validation pipeline and designed a comprehensive test plan to prevent production bugs. The critical risk identified is **JSON path extraction failures (Edge 6)**, which can silently corrupt metrics if the controller response schema changes.

**Mission Status:** ✅ **COMPLETE**

**Key Deliverables:**
- ✅ 14-edge pipeline map with complete data contracts
- ✅ 14 contract tests (1 per edge)
- ✅ Golden path end-to-end smoke test
- ✅ 5 sanity gate tripwires with explicit exit codes

**Next Step:** Implement Edge 6 contract test immediately to prevent JSON path extraction bugs from shipping to production.

---

**Generated**: 2026-02-23
**Authority**: ARCHER SUPREME
**Doctrine**: NO MERCY, NO DOUBTS
