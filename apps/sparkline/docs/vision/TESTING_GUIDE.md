# Sparkline Vision Testing Guide

## Overview

This guide documents the comprehensive test suite for the Sparkline Vision analysis system, focusing on edge cases, security, adversarial inputs, regression testing, and performance validation.

## Test Suite Organization

### 1. Edge Cases Test Suite (`edge_cases_test.exs`)

Tests boundary conditions and unusual inputs to ensure graceful handling:

#### Input Validation
- **Empty/Null Inputs**: Tests empty strings, nil values
- **Malformed URLs**: Invalid protocols, missing components
- **Large Files**: 100MB+ images, memory limits
- **Corrupted Data**: Invalid PNG/JPEG headers
- **Unsupported Formats**: BMP, TIFF, WebP, PDF, video files

#### OCR Edge Cases
- **No Text Images**: Pure visual content without text
- **Symbol/Emoji Only**: Non-alphabetic characters
- **Low Quality Scans**: Blurry, unreadable text
- **Multi-language**: Mixed scripts and languages
- **Special Characters**: URLs with spaces, brackets, fragments

#### API Behavior
- **Timeouts**: Slow responses, network delays
- **Rate Limiting**: 429 responses, retry logic
- **Cost Limits**: Budget enforcement mid-analysis
- **Network Failures**: Unreachable hosts, connection drops

#### Confidence Boundaries
- **Zero Confidence**: base_epistemic_confidence = 0.0
- **Perfect Confidence**: base_epistemic_confidence = 1.0
- **Missing Parameters**: Defaults and nil handling
- **Invalid Providers**: Non-existent provider selection

### 2. Security Test Suite (`security_test.exs`)

Validates protection against security vulnerabilities:

#### Injection Prevention
- **SQL Injection**: Malicious SQL in URLs and parameters
- **XSS Attacks**: Script tags, event handlers, JavaScript URLs
- **Command Injection**: Shell commands, system calls
- **NoSQL Injection**: MongoDB operators, regex patterns
- **Path Traversal**: Directory traversal, file access attempts

#### File Security
- **Executable Detection**: .exe, .sh, .bat files as images
- **Content Validation**: MIME type vs extension verification
- **Polyglot Files**: Files valid as multiple formats
- **Zip Bombs**: Suspicious compression ratios

#### Output Sanitization
- **OCR Text**: HTML/JS removal from text results
- **Vision Results**: Sanitized descriptions and metadata
- **EXIF/IPTC**: Cleaned metadata fields
- **Error Messages**: No sensitive information leakage

#### Access Control
- **SSRF Prevention**: Blocks internal network access
- **DNS Rebinding**: Validates DNS resolution
- **Rate Limiting**: Per-user/IP limits enforced
- **Resource Limits**: Memory and CPU protection
- **Authentication**: API key validation

### 3. Adversarial Test Suite (`adversarial_test.exs`)

Tests against intentionally malicious inputs:

#### Cost Exploitation
- **Maximum Cost Images**: High resolution, complex analysis
- **Rapid Accumulation**: Sequential expensive operations
- **Precision Errors**: Decimal/float manipulation attempts
- **Budget Bypass**: Attempts to exceed $0.30 ceiling

#### Authority Manipulation
- **Fake Credentials**: False institutional affiliations
- **Logo Spoofing**: Manipulated institutional logos
- **Peer Review Claims**: Excessive validation markers
- **Citation Forgery**: Fake DOIs and references

#### OCR Confusion
- **Similar Characters**: l/1/I, O/0, S/5 confusion
- **Homoglyphs**: Cyrillic/Latin character mixing
- **Steganography**: Hidden patterns in text
- **Encoding Tricks**: Unicode manipulation

#### Visual Deception
- **Misleading Charts**: Manipulated scales and axes
- **Deepfakes**: AI-generated content detection
- **Watermark Removal**: Tampering artifacts
- **Image Manipulation**: Photoshop detection

#### System Gaming
- **Confidence Inflation**: Circular references, duplicate sources
- **Cache Poisoning**: Malicious cache keys
- **Protocol Confusion**: FTP, Gopher, LDAP attempts
- **DoS Attacks**: Rapid-fire requests, slowloris

### 4. Regression Test Suite (`regression_test.exs`)

Golden test cases that must never break:

#### Core Scenarios
- **Scientific Paper**: High confidence, low laundering risk
- **Social Media**: Low confidence, high laundering risk
- **Handwritten Note**: Low OCR quality, unreadable regions
- **Corporate Dashboard**: High visual authority

#### Quality Baselines
- **Minimal Input**: Basic system behavior
- **OCR-Only**: Text extraction without vision
- **Vision-Only**: Visual analysis without OCR
- **Multi-language**: Unicode and script handling

#### Error Handling
- **Partial Failures**: Graceful degradation
- **Cost Ceiling**: Strict $0.30 enforcement
- **Timeout Recovery**: Partial results preservation

#### Safety Features
- **Hallucination Detection**: Contradiction identification
- **Truth Laundering**: Authority signal detection
- **Platform Stability**: Request IDs, timestamps, metadata

### 5. Performance Test Suite (`performance_test.exs`)

System behavior under load and stress:

#### Concurrent Load
- **100 Concurrent Analyses**: Throughput and latency
- **Varying Complexity**: Simple vs complex analysis
- **Sustained Load**: 30-second stress test

#### Resource Management
- **Memory Usage**: Leak detection, GC behavior
- **CPU Utilization**: Multi-core efficiency
- **Network Bandwidth**: Connection pooling

#### Performance Optimization
- **Batch Processing**: Parallel vs sequential
- **Cache Performance**: Hit rates and latency
- **Request Cancellation**: Graceful shutdown

#### Limits and Recovery
- **Concurrency Limits**: Maximum parallel requests
- **Cost Accumulation**: Budget tracking under load
- **Degradation**: Behavior under extreme load
- **Recovery**: Return to normal after spikes

## Running Tests

### Run All Vision Tests
```bash
mix test test/sparkline/vision/
```

### Run Specific Test Suite
```bash
# Edge cases only
mix test test/sparkline/vision/edge_cases_test.exs

# Security tests only
mix test test/sparkline/vision/security_test.exs

# Adversarial tests only
mix test test/sparkline/vision/adversarial_test.exs

# Regression tests only
mix test test/sparkline/vision/regression_test.exs

# Performance tests (excluded by default)
mix test test/sparkline/vision/performance_test.exs --only performance
```

### Run with Coverage
```bash
mix test test/sparkline/vision/ --cover
```

### Run in CI/CD
```bash
# Exclude performance tests in CI
mix test test/sparkline/vision/ --exclude performance
```

## Test Configuration

### Mock Responses
Tests use `test_mode: true` to enable mock responses:

```elixir
opts = [
  test_mode: true,
  mock_ocr_response: %{text: "Mocked text", regions: [...]},
  mock_vision_response: %{description: "Mocked description"},
  mock_costs: %{ocr: Decimal.new("0.01"), vision: Decimal.new("0.02")}
]
```

### Performance Tags
Performance tests are tagged and excluded by default:

```elixir
@tag :performance
test "handles 100 concurrent analyses" do
  # Heavy test excluded from regular runs
end
```

### Timeout Configuration
Different timeouts for different test types:

```elixir
# Regular tests: 60 seconds default
@tag timeout: 60_000

# Performance tests: Extended timeout
@tag timeout: 120_000

# Quick tests: Reduced timeout
@tag timeout: 5_000
```

## Test Metrics

### Coverage Targets
- **Edge Cases**: 100% of boundary conditions
- **Security**: 100% of known attack vectors
- **Adversarial**: 90% of gaming attempts
- **Regression**: 100% of golden paths
- **Performance**: Key metrics under load

### Performance Baselines
- **Average Response**: < 2 seconds
- **Concurrent Handling**: 100+ requests
- **Memory Usage**: < 100MB increase
- **Success Rate**: > 95% under load
- **Cost Compliance**: 100% under $0.30

### Security Requirements
- **Zero SQL Injection**: All attempts blocked
- **Zero XSS**: All scripts sanitized
- **Zero Path Traversal**: All attempts rejected
- **Rate Limiting**: Enforced per user/IP
- **SSRF Prevention**: Internal networks protected

## Continuous Improvement

### Adding New Tests

When adding new features or fixing bugs:

1. **Edge Case**: Add test for boundary condition
2. **Security**: Add test if security-related
3. **Adversarial**: Add test for potential exploit
4. **Regression**: Add golden test for core behavior
5. **Performance**: Add benchmark if performance-critical

### Test Maintenance

Regular maintenance tasks:

- **Update Fixtures**: Keep test data current
- **Review Failures**: Investigate flaky tests
- **Performance Baselines**: Adjust for hardware changes
- **Security Vectors**: Add new attack patterns
- **Documentation**: Keep this guide updated

## Test Helpers

### Common Test Patterns

```elixir
# Testing error conditions
assert match?({:error, :expected_error}, result) or
       match?({:error, {:expected_error, _}}, result)

# Testing warnings
assert "Expected warning" in result.warnings

# Testing cost limits
assert Decimal.compare(result.cost.total, Decimal.new("0.30")) in [:lt, :eq]

# Testing confidence bounds
assert result.confidence.final >= min and result.confidence.final <= max
```

### Mock Helpers

```elixir
# Mock expensive API calls
def mock_vision_api(response) do
  opts = [
    test_mode: true,
    mock_vision_response: response
  ]
end

# Mock OCR responses
def mock_ocr_response(text, confidence) do
  %{
    text: text,
    regions: [%{text: text, confidence: confidence}]
  }
end
```

## Troubleshooting

### Common Issues

1. **Timeout in Tests**: Increase timeout or use mock mode
2. **Flaky Tests**: Check for race conditions or external dependencies
3. **Memory Issues**: Run performance tests separately
4. **Mock Failures**: Ensure test_mode flag is set

### Debug Options

```elixir
# Enable debug logging
opts = [debug: true, verbose: true]

# Capture detailed timing
opts = [capture_metrics: true]

# Force specific provider
opts = [provider: :openai, skip_auto_selection: true]
```

## Best Practices

1. **Use Mocks**: Avoid real API calls in tests
2. **Test Isolation**: Each test should be independent
3. **Clear Assertions**: Specific error messages
4. **Performance Tags**: Tag resource-intensive tests
5. **Documentation**: Document why test exists
6. **Deterministic**: Avoid random data when possible
7. **Coverage**: Aim for comprehensive coverage
8. **Security First**: Test security before features

## Contact

For questions or issues with tests:
- Review test output carefully
- Check this documentation
- Consult team for complex issues
- Update tests when fixing bugs

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
