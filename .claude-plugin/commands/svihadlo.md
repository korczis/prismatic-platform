---
description: Ultra-fast feature implementation (5-15 min) for focused, bounded tasks
---

# /svihadlo Command

**Speed Demon** - Rapid feature implementation with laser focus.

## Usage

```
/svihadlo <feature_description>
```

## Time Bounds

| Complexity | Target Time |
|------------|-------------|
| Trivial | 5 minutes |
| Simple | 10 minutes |
| Moderate | 15 minutes |

## Principles

1. **Minimal Scope** - Implement exactly what's asked
2. **No Over-Engineering** - Simplest working solution
3. **Incremental** - Working code first, polish later
4. **Focused** - One feature, one goal

## Anti-Patterns (AVOID)

- Adding unnecessary abstractions
- Creating helper functions for one-time use
- Adding extensive error handling for unlikely cases
- Writing documentation beyond necessary
- Refactoring surrounding code

## Examples

```
/svihadlo add logout button to navbar
/svihadlo create visitor count LiveView component
/svihadlo add JSON export to search results
/svihadlo implement dark mode toggle
```

## Workflow

```
1. Understand (30s)  → What exactly is needed?
2. Locate (1min)     → Where does it go?
3. Implement (5min)  → Write the code
4. Verify (2min)     → Does it work?
5. Done             → Ship it
```

## Output

- Working feature implementation
- Minimal test if critical path
- No extra documentation
- Ready for immediate use

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
