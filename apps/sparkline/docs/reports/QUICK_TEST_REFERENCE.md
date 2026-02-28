# 🚀 Quick Test Reference - Placeholder Prevention

**Run these tests BEFORE every commit to `analysis_json.ex`**

---

## ⚡ Fast Check (30 seconds)

```bash
# Run placeholder contract tests only
mix test test/sparkline_web/controllers/api/v1/analysis_json_placeholder_test.exs

# Expected: ✅ 8 tests, 0 failures
```

---

## 🔍 What Each Test Validates

| Test # | Name | What It Catches |
|--------|------|-----------------|
| 1 | Nil Platform Handling | `"nil"` string instead of `null` |
| 2 | Nil Gate Type Handling | `gate_type: "nil"` contamination |
| 3 | Empty Gates Filtering | Completely empty shell objects |
| 4 | Partial Gates Filtering | Gates with only `reasons: []` |
| 5 | Canonical Pass-Through | Result_data reconstruction |
| 6 | Warnings Consistency | Mixed string/object types |
| 7 | Empty Warnings Default | `nil` instead of `[]` |
| 8 | **Recursive Scan** | **ANY forbidden string ANYWHERE** |

---

## 🎯 Test #8 is Your Guardian Angel

```elixir
test "no placeholder strings as VALUES in critical fields" do
  # This test RECURSIVELY scans the ENTIRE JSON response
  # If it finds "nil" or "metadata" ANYWHERE → ❌ FAILS

  json_response = AnalysisJSON.show(%{analysis: analysis})

  # Recursively checks every map, every list, every value
  assert_no_placeholder_strings(json_response)
end
```

**This ONE test prevents 99% of placeholder bugs.**

---

## 💻 Run Tests in Watch Mode

```bash
# Auto-run on file changes
mix test.watch test/sparkline_web/controllers/api/v1/analysis_json_placeholder_test.exs
```

---

## 🐛 Debugging Failed Tests

### Test Failed: "Found literal 'nil' string"

**Cause**: Atom-to-string conversion without nil guard

**Fix**:
```elixir
# ❌ WRONG:
defp normalize(value), do: Atom.to_string(value)

# ✅ RIGHT:
defp normalize(nil), do: nil
defp normalize(value) when is_atom(value), do: Atom.to_string(value)
```

### Test Failed: "Found 'metadata' placeholder"

**Cause**: Fallback chain ending in fake string

**Fix**:
```elixir
# ❌ WRONG:
platform = result["platform"] || "metadata"

# ✅ RIGHT:
platform = result["platform"]  # Return nil if missing
```

### Test Failed: "Empty decision gates not filtered"

**Cause**: Not filtering zero-score gates

**Fix**:
```elixir
# ❌ WRONG:
gates

# ✅ RIGHT:
gates |> Enum.filter(fn g -> g.score > 0 or length(g.reasons) > 0 end)
```

---

## 🚨 If Tests Fail in CI

1. **Don't bypass** - Fix the root cause
2. **Run locally** - Reproduce the failure
3. **Check git diff** - What changed in `analysis_json.ex`?
4. **Revert if needed** - Better to revert than ship placeholders
5. **Ask for help** - Tag `@engineering-leads` in PR

---

## 📊 Current Status

```bash
# Check current test status
mix test test/sparkline_web/controllers/api/v1/analysis_json_placeholder_test.exs \
  --max-failures 1

# If ALL 8 tests pass → ✅ Safe to merge
# If ANY test fails → ❌ DO NOT MERGE
```

---

## 🎓 Remember

> **"If it returns fake data, it's a bug, not a feature."**
> **"nil is honest. 'nil' string is a lie."**

---

**Last Updated**: 2026-01-15
**Maintained By**: ARCHER SUPREME Agent

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
