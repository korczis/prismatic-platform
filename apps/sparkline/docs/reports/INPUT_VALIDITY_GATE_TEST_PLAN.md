# Input Validity Gate - Comprehensive Test Plan

## Executive Summary

Comprehensive test plan for the Input Validity Gate system that protects the Sparkline analysis engine from nonsensical inputs and prevents unnecessary credit consumption.

## Test Categories

### 1. Deterministic Validation Tests

#### Empty/Whitespace Tests
| Input | Expected Result | Failure Code | Layer |
|-------|----------------|--------------|-------|
| `""` | Invalid | `empty` | deterministic |
| `"   "` | Invalid | `empty` | deterministic |
| `"\t\n\r"` | Invalid | `empty` | deterministic |
| `"      \n\n\n"` | Invalid | `empty` | deterministic |

#### Length Validation Tests
| Input | Expected Result | Failure Code | Layer |
|-------|----------------|--------------|-------|
| `"hi"` | Invalid | `too_short` | deterministic |
| `"test"` | Invalid | `too_short` | deterministic |
| `"short txt"` | Invalid | `too_short` | deterministic |
| `"Valid text!"` | Valid | - | - |

#### Keyboard Mashing Tests
| Input | Expected Result | Failure Code | Layer |
|-------|----------------|--------------|-------|
| `"asdfasdfasdf"` | Invalid | `keyboard_mash` | deterministic |
| `"qwertyqwerty"` | Invalid | `keyboard_mash` | deterministic |
| `"asdfjkl;asdfjkl;"` | Invalid | `keyboard_mash` | deterministic |
| `"zxcvbnmzxcvbnm"` | Invalid | `keyboard_mash` | deterministic |
| `"1234567890123456"` | Invalid | `keyboard_mash` | deterministic |

#### Repetitive Character Tests
| Input | Expected Result | Failure Code | Layer |
|-------|----------------|--------------|-------|
| `"aaaaaaaaaa"` | Invalid | `repetitive` | deterministic |
| `"bbbbbbbbbbb"` | Invalid | `repetitive` | deterministic |
| `"111111111111"` | Invalid | `repetitive` | deterministic |
| `"............."` | Invalid | `repetitive` | deterministic |
| `"aaaa bbbb cccc"` | Invalid | `repetitive` | deterministic |

#### Escape Sequence Tests
| Input | Expected Result | Failure Code | Layer |
|-------|----------------|--------------|-------|
| `"\\n\\t\\r"` | Invalid | `escape_sequences` | deterministic |
| `"\\x41\\x42\\x43"` | Invalid | `escape_sequences` | deterministic |
| `"\\u0041\\u0042"` | Invalid | `escape_sequences` | deterministic |
| `"\\d\\w\\s"` | Invalid | `escape_sequences` | deterministic |

### 2. Heuristic Validation Tests

#### Word Recognition Tests
| Input | Expected Result | Failure Code | Layer |
|-------|----------------|--------------|-------|
| `"xqz vfg bhj mkl"` | Invalid | `unclear_intent` | heuristic |
| `"bcdfghjklmnpqrstvwxyz"` | Invalid | `unclear_intent` | heuristic |
| `"zzz xxx ccc vvv"` | Invalid | `unclear_intent` | heuristic |
| `"proper english words"` | Valid | - | - |

#### Random Gibberish Tests
| Input | Expected Result | Failure Code | Layer |
|-------|----------------|--------------|-------|
| `"fg hjk lm np qrs"` | Invalid | `random_characters` | heuristic |
| `"abc def ghi jkl"` | Invalid | `random_characters` | heuristic |
| `"xyz uvw rst opq"` | Invalid | `random_characters` | heuristic |

#### Malformed Encoding Tests
| Input | Expected Result | Failure Code | Layer |
|-------|----------------|--------------|-------|
| `"test\x00content"` | Invalid | `malformed_encoding` | heuristic |
| `"data\x7Fmore"` | Invalid | `malformed_encoding` | heuristic |
| `"text�replacement"` | Invalid | `malformed_encoding` | heuristic |

### 3. Edge Case Tests

#### The Specific Example
| Input | Expected Result | Failure Code | Confidence |
|-------|----------------|--------------|------------|
| `"lknklndsgklfnsů\\d?"` | Invalid | `nonsensical` or `unclear_intent` | > 0.7 |

#### Mixed Valid/Invalid
| Input | Expected Result | Notes |
|-------|----------------|-------|
| `"hello asdfqwerty"` | Invalid | Valid word + keyboard mash |
| `"This is asdfasdf"` | Invalid | Valid start, invalid end |
| `"qwerty this is valid"` | Invalid | Invalid start, valid end |
| `"Valid text here!"` | Valid | All valid content |

#### Borderline Cases
| Input | Expected Result | Notes |
|-------|----------------|-------|
| `"Valid text"` | Valid | Exactly at minimum length |
| `"Valid tex"` | Invalid | One char below minimum |
| `"ababababcd"` | Invalid | Repetitive with slight variation |

### 4. Valid Content Tests

#### Standard Sentences
| Input | Expected Result |
|-------|----------------|
| `"This is a valid sentence."` | Valid |
| `"Machine learning is amazing!"` | Valid |
| `"How can I help you today?"` | Valid |
| `"The product launch was successful."` | Valid |

#### With Special Characters
| Input | Expected Result |
|-------|----------------|
| `"🚀 Launch day!"` | Valid |
| `"Results: +200% growth 📈"` | Valid |
| `"Check @company #innovation"` | Valid |
| `"Visit https://example.com"` | Valid |

#### Multi-language
| Input | Expected Result |
|-------|----------------|
| `"Bonjour le monde!"` | Valid |
| `"Hola mundo!"` | Valid |
| `"你好世界"` | Valid (if supported) |
| `"Hello world! こんにちは"` | Valid |

### 5. Integration Tests

#### API Endpoint Tests

##### Test 1: Invalid Content Rejection
```bash
curl -X POST /api/v1/analyze \
  -d '{"content": "asdfasdfasdf"}'

Expected: 400 Bad Request
Response includes: "invalid_content", "keyboard_mash"
Credits charged: false
```

##### Test 2: Valid Content Processing
```bash
curl -X POST /api/v1/analyze \
  -d '{"content": "This is valid content for analysis."}'

Expected: 202 Accepted
Credits charged: true
Analysis executed: true
```

##### Test 3: Image-Only Bypass
```bash
curl -X POST /api/v1/analyze \
  -d '{"image_url": "https://example.com/image.jpg"}'

Expected: 202 Accepted
No text validation performed
```

### 6. Performance Tests

#### Latency Requirements
| Scenario | Max Latency | Target Latency |
|----------|-------------|----------------|
| Deterministic validation | 5ms | < 1ms |
| Heuristic validation | 10ms | < 5ms |
| LLM classification | 500ms | < 200ms |
| Large text (10KB) | 20ms | < 10ms |

#### Throughput Tests
- 1000 validations/second minimum
- No memory leaks over 1M validations
- CPU usage < 5% for normal load

### 7. Frontend Integration Tests

#### Form Validation
1. Enter "asdf" → Error shown immediately
2. Enter "aaaaaaa" → Error shown
3. Enter valid text → Submit enabled
4. Paste gibberish → Error, submit blocked

#### Credit Protection
1. Submit invalid content → No credit deduction
2. Check credit balance before/after
3. Verify error message shows "credits_protected: true"

### 8. LLM Classifier Tests

#### Trigger Conditions
| Content | Suspicion Score | LLM Triggered? |
|---------|----------------|----------------|
| `"maybe ok"` | 0.3 | No |
| `"hmm xyz"` | 0.6 | Yes |
| `"x y z a b"` | 0.8 | Yes |

#### LLM Response Handling
| LLM Response | Final Result |
|--------------|--------------|
| `{"valid": true, "confidence": 0.7}` | Valid |
| `{"valid": false, "confidence": 0.2}` | Invalid |
| `{"valid": true, "confidence": 0.4}` | Invalid (conservative) |
| LLM timeout/error | Invalid (conservative) |

### 9. Regression Tests

Ensure new validation doesn't break existing valid use cases:

#### Must Still Work
- Product descriptions
- Social media posts
- Blog content
- Technical documentation
- Marketing copy
- User comments
- Search queries
- Chat messages

### 10. Security Tests

#### Injection Attempts
| Input | Expected Result | Notes |
|-------|----------------|-------|
| SQL injection patterns | Invalid or Sanitized | No DB execution |
| Script tags | Invalid or Escaped | No XSS |
| Command injection | Invalid | No shell execution |
| Path traversal | Invalid | No file access |

### 11. Monitoring Tests

#### Metrics Collection
- Validation success/failure rates
- Layer hit rates (deterministic vs heuristic vs LLM)
- Average latency per layer
- Credit savings calculation
- False positive tracking

#### Alert Conditions
- False positive rate > 1%
- LLM classifier usage > 10%
- Validation latency > 100ms (P95)
- Credit protection failure

## Test Execution Plan

### Phase 1: Unit Tests (Day 1)
```bash
mix test test/sparkline/analysis/validity_gate_test.exs
```
- All deterministic tests pass
- All heuristic tests pass
- Edge cases handled correctly

### Phase 2: Integration Tests (Day 2)
```bash
mix test test/sparkline_web/controllers/api/v1/analysis_validity_gate_integration_test.exs
```
- API endpoints properly integrated
- Credit protection verified
- Error responses correct

### Phase 3: Performance Tests (Day 3)
- Load testing with Apache Bench or wrk
- Memory profiling with :observer
- CPU profiling with :fprof

### Phase 4: End-to-End Tests (Day 4)
- Frontend form validation
- Complete user flow testing
- Credit consumption verification

### Phase 5: Production Validation (Day 5)
- Deploy to staging
- Monitor metrics for 24 hours
- Collect false positive reports
- Tune thresholds if needed

## Success Criteria

### Functional
- ✅ 100% of nonsensical inputs rejected
- ✅ < 0.1% false positive rate
- ✅ No credits charged for invalid inputs
- ✅ All test cases pass

### Performance
- ✅ P50 latency < 1ms
- ✅ P95 latency < 10ms
- ✅ P99 latency < 100ms
- ✅ Handles 1000 req/sec

### Business
- ✅ 90%+ reduction in wasted credits
- ✅ No increase in support tickets
- ✅ User satisfaction maintained
- ✅ Frontend properly blocks invalid submissions

## Risk Mitigation

### Risk 1: Over-aggressive Validation
**Mitigation**: Conservative thresholds, extensive valid content testing

### Risk 2: LLM Classifier Latency
**Mitigation**: Only trigger for suspicious content, timeout protection

### Risk 3: False Positives
**Mitigation**: Monitoring, quick rollback capability, feature flag

### Risk 4: Breaking Changes
**Mitigation**: Backward compatibility layer, gradual rollout

## Rollback Plan

If issues detected in production:

1. **Immediate**: Feature flag to disable ValidityGate
2. **Quick Fix**: Adjust thresholds via config
3. **Rollback**: Revert to NonsenseDetector
4. **Investigation**: Analyze logs and metrics

## Sign-off

- [ ] Engineering Lead
- [ ] QA Lead
- [ ] Product Manager
- [ ] DevOps/SRE

---

**Test Plan Version**: 1.0.0
**Created**: 2025-01-14
**Authority**: SUPREME COMMAND

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
