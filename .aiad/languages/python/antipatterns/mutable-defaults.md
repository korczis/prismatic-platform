# Python Antipattern: Mutable Default Arguments

**Severity**: HIGH ⚠️
**Category**: Correctness / Bugs
**Detection**: Automated via `pylint` (W0102)

---

## ⚠️ The Problem

Python evaluates default arguments **ONCE** at function definition time, not at call time. Using mutable objects (list, dict, set) as defaults causes unexpected behavior.

```python
# ❌ CRITICAL BUG - Mutable default argument
def add_item(item, items=[]):
    """BAD: items list is shared across all calls!"""
    items.append(item)
    return items

# Unexpected behavior:
print(add_item(1))  # [1]
print(add_item(2))  # [1, 2]  <- Still has previous value!
print(add_item(3))  # [1, 2, 3]  <- Keeps growing!
```

**Why**: The list `[]` is created ONCE when the function is defined, then reused for all subsequent calls.

---

## ✅ The Solutions

### Option 1: Use None as Default

```python
from typing import List, Optional

def add_item(item: str, items: Optional[List[str]] = None) -> List[str]:
    """
    Add item to list.

    Args:
        item: Item to add
        items: Optional list to append to. Defaults to new list.

    Returns:
        List with item added
    """
    if items is None:
        items = []

    items.append(item)
    return items

# Correct behavior:
print(add_item(1))  # [1]
print(add_item(2))  # [2]  <- Separate list!
print(add_item(3))  # [3]  <- Each call gets new list!
```

### Option 2: Use Sentinel Value

```python
_SENTINEL = object()

def add_item(item, items=_SENTINEL):
    """Use sentinel to detect if argument was provided."""
    if items is _SENTINEL:
        items = []

    items.append(item)
    return items
```

### Option 3: Document Immutable Default (Rare)

```python
def greet(name, greeting="Hello"):
    """
    Greet someone.

    Args:
        name: Person's name
        greeting: Greeting message (immutable string is safe)

    Returns:
        Greeting string
    """
    return f"{greeting}, {name}!"

# Safe because strings are immutable
print(greet("Alice"))  # "Hello, Alice!"
print(greet("Bob"))    # "Hello, Bob!"
```

---

## 🔍 Detection

**Pylint Warning** (W0102):
```
dangerous-default-value (W0102): Dangerous default value [] as argument
```

**Automated Check**:
```bash
pylint --disable=all --enable=W0102 **/*.py
```

---

## 📖 Examples

### ❌ Common Mistakes

```python
# Dict default
def add_config(key, value, config={}):  # ❌ BAD
    config[key] = value
    return config

# Set default
def add_tag(tag, tags=set()):  # ❌ BAD
    tags.add(tag)
    return tags

# Custom object default
class Counter:
    def __init__(self):
        self.count = 0

def increment(counter=Counter()):  # ❌ BAD
    counter.count += 1
    return counter.count
```

### ✅ Correct Alternatives

```python
from typing import Dict, Set, Optional

# Dict with None default
def add_config(
    key: str,
    value: Any,
    config: Optional[Dict[str, Any]] = None
) -> Dict[str, Any]:
    if config is None:
        config = {}

    config[key] = value
    return config

# Set with None default
def add_tag(tag: str, tags: Optional[Set[str]] = None) -> Set[str]:
    if tags is None:
        tags = set()

    tags.add(tag)
    return tags

# Factory function for complex defaults
def create_counter():
    return Counter()

def increment(counter: Optional[Counter] = None) -> int:
    if counter is None:
        counter = create_counter()

    counter.count += 1
    return counter.count
```

---

## 🎓 Why This Happens

### Python's Evaluation Model

```python
# Function definition creates default ONCE
def func(items=[]):  # <- This list is created NOW
    pass

# All calls share the SAME list object
func()  # Uses the ONE list
func()  # Uses the SAME list
func()  # Still using the SAME list

# Proof:
def demo(items=[]):
    print(f"List ID: {id(items)}")
    items.append("x")
    return items

demo()  # List ID: 140234567890
demo()  # List ID: 140234567890  <- SAME object!
demo()  # List ID: 140234567890
```

### Function Attributes

```python
def func(items=[]):
    items.append("x")
    return items

# Defaults are stored in function object
print(func.__defaults__)  # ([],)

func()  # Returns ["x"]
print(func.__defaults__)  # (["x"],)  <- Modified!

func()  # Returns ["x", "x"]
print(func.__defaults__)  # (["x", "x"],)  <- Still modifying!
```

---

## 💡 When Mutable Defaults Are "Useful" (Anti-Pattern!)

Some developers intentionally exploit this for caching:

```python
# ❌ CLEVER BUT CONFUSING - Avoid this pattern
def fibonacci(n, cache={}):
    """Calculate fibonacci with memoization via default dict."""
    if n in cache:
        return cache[n]

    if n <= 1:
        result = n
    else:
        result = fibonacci(n-1) + fibonacci(n-2)

    cache[n] = result
    return result

# Works, but CONFUSING and hard to test
```

**Better Alternative**:
```python
# ✅ CLEAR INTENT - Use explicit decorator or class
from functools import lru_cache

@lru_cache(maxsize=None)
def fibonacci(n: int) -> int:
    """Calculate fibonacci with proper memoization."""
    if n <= 1:
        return n
    return fibonacci(n-1) + fibonacci(n-2)

# Clear, explicit, testable, standard library
```

---

## 🧪 Testing for This Issue

```python
import pytest

# Test that demonstrates the bug
def test_mutable_default_bug():
    """This test would FAIL with mutable default."""
    def buggy_func(items=[]):
        items.append("x")
        return items

    result1 = buggy_func()
    result2 = buggy_func()

    # These should be independent lists
    assert result1 is not result2, "Should create new lists!"
    assert len(result1) == 1, "Should have one item"
    assert len(result2) == 1, "Should have one item"
```

---

## 🔗 Related Patterns

*Additional antipattern and best practice documentation will be added as the Python language guide expands.*

---

**Enforcement Level**: WARNING (pylint W0102)
**Auto-Fix Available**: No (requires refactoring)
**Related Checks**: `pylint`, `flake8-bugbear`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
