# Python Best Practices

**Version**: 1.0.0
**Last Updated**: 2025-11-11
**Enforcement**: Automated via quality gates

---

## 🎯 Core Principles

### 1. Type Safety with Type Hints
- **ALWAYS** use type hints for function signatures
- **PREFER** `typing` module for complex types
- **USE** mypy for static type checking

### 2. Code Style (PEP 8)
- **FOLLOW** PEP 8 style guide rigorously
- **USE** `black` for automatic formatting
- **ENFORCE** with `flake8` and `pylint`

### 3. Error Handling
- **NEVER** use bare `except:` clauses
- **ALWAYS** catch specific exceptions
- **PREFER** context managers for resource management

### 4. Performance & Idioms
- **PREFER** list comprehensions over `map()/filter()`
- **USE** generators for large datasets
- **AVOID** unnecessary list copies

### 5. Documentation & Testing
- **ALL** functions need docstrings (Google style)
- **ALL** modules need module-level docstrings
- **COMPREHENSIVE** test coverage (≥80%)

---

## 📋 Quality Gates Checklist

Every code change must pass:

- [ ] `black --check .`
- [ ] `flake8 .`
- [ ] `pylint **/*.py`
- [ ] `mypy .`
- [ ] `pytest --cov=. --cov-report=html`
- [ ] `bandit -r . -ll` (security)
- [ ] `safety check` (dependency vulnerabilities)

---

## 🏗️ Code Patterns

### Type Hints

✅ **CORRECT**:
```python
from typing import List, Dict, Optional, Union

def process_users(
    users: List[Dict[str, str]],
    filter_active: bool = True
) -> Optional[List[str]]:
    """
    Process user list and return active usernames.

    Args:
        users: List of user dictionaries
        filter_active: Whether to filter active users only

    Returns:
        List of usernames or None if empty
    """
    if not users:
        return None

    result = [
        user["username"]
        for user in users
        if not filter_active or user.get("active", False)
    ]

    return result if result else None
```

### Context Managers

✅ **CORRECT**:
```python
from contextlib import contextmanager
from typing import Generator

@contextmanager
def database_connection(db_url: str) -> Generator[Connection, None, None]:
    """Provide a database connection with automatic cleanup."""
    conn = connect(db_url)
    try:
        yield conn
    finally:
        conn.close()

# Usage
with database_connection("postgresql://...") as conn:
    conn.execute("SELECT * FROM users")
```

### Data Classes

✅ **CORRECT**:
```python
from dataclasses import dataclass, field
from typing import List
from datetime import datetime

@dataclass
class User:
    """Represents a user in the system."""
    id: int
    username: str
    email: str
    created_at: datetime = field(default_factory=datetime.now)
    roles: List[str] = field(default_factory=list)

    def is_admin(self) -> bool:
        """Check if user has admin role."""
        return "admin" in self.roles
```

---

## ⚠️ Common Antipatterns

See [antipatterns/](./antipatterns/) for detailed examples:
- [Mutable Default Arguments](./antipatterns/mutable-defaults.md) ✅ Available

*Additional antipattern documentation (global state, bare except clauses, string concatenation, generators) will be added as the Python language guide expands.*

---

## 🧪 Testing Standards

### Unit Tests with pytest

```python
import pytest
from myapp.calculator import add, divide

def test_add_positive_numbers():
    """Test adding two positive numbers."""
    assert add(2, 3) == 5

def test_add_negative_numbers():
    """Test adding two negative numbers."""
    assert add(-2, -3) == -5

def test_divide_by_zero():
    """Test division by zero raises ValueError."""
    with pytest.raises(ValueError, match="Cannot divide by zero"):
        divide(10, 0)

@pytest.mark.parametrize("a,b,expected", [
    (1, 1, 2),
    (0, 0, 0),
    (-1, 1, 0),
    (100, 200, 300),
])
def test_add_parametrized(a, b, expected):
    """Test add with multiple inputs."""
    assert add(a, b) == expected
```

### Integration Tests

```python
import pytest
from myapp import create_app

@pytest.fixture
def app():
    """Create test application."""
    app = create_app(testing=True)
    with app.app_context():
        yield app

@pytest.fixture
def client(app):
    """Create test client."""
    return app.test_client()

def test_api_health_check(client):
    """Test health check endpoint."""
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json == {"status": "healthy"}
```

---

## 📚 Documentation Standards

### Module Documentation

```python
"""
User management module.

This module provides functions for user CRUD operations,
authentication, and authorization.

Example:
    >>> from myapp.users import create_user
    >>> user = create_user("john", "john@example.com")
    >>> user.username
    'john'
"""
```

### Function Documentation (Google Style)

```python
def process_data(
    data: List[Dict[str, Any]],
    filter_fn: Optional[Callable[[Dict], bool]] = None,
    sort_key: Optional[str] = None
) -> List[Dict[str, Any]]:
    """
    Process and filter data with optional sorting.

    This function filters the input data using the provided
    filter function and optionally sorts the results.

    Args:
        data: List of dictionaries to process
        filter_fn: Optional function to filter items. Defaults to None.
        sort_key: Optional key to sort results by. Defaults to None.

    Returns:
        Processed list of dictionaries

    Raises:
        ValueError: If data is empty
        KeyError: If sort_key not found in items

    Example:
        >>> data = [{"name": "Alice", "age": 30}, {"name": "Bob", "age": 25}]
        >>> process_data(data, filter_fn=lambda x: x["age"] > 26)
        [{"name": "Alice", "age": 30}]
    """
    if not data:
        raise ValueError("Data cannot be empty")

    # Filter data
    result = data if filter_fn is None else [item for item in data if filter_fn(item)]

    # Sort if requested
    if sort_key:
        try:
            result = sorted(result, key=lambda x: x[sort_key])
        except KeyError as e:
            raise KeyError(f"Sort key '{sort_key}' not found") from e

    return result
```

---

## 🚀 Performance Guidelines

### List Comprehensions vs map/filter

✅ **CORRECT** (Pythonic):
```python
# List comprehension
squares = [x**2 for x in range(10)]

# Generator expression for large datasets
squares = (x**2 for x in range(1000000))

# Filter with comprehension
evens = [x for x in range(10) if x % 2 == 0]
```

❌ **INCORRECT** (Less readable):
```python
# Using map/filter (less Pythonic)
squares = list(map(lambda x: x**2, range(10)))
evens = list(filter(lambda x: x % 2 == 0, range(10)))
```

### Generators for Memory Efficiency

✅ **CORRECT**:
```python
def read_large_file(filename: str) -> Generator[str, None, None]:
    """Read large file line by line without loading into memory."""
    with open(filename, 'r') as f:
        for line in f:
            yield line.strip()

# Usage
for line in read_large_file("huge_file.txt"):
    process(line)  # Memory efficient
```

❌ **INCORRECT**:
```python
def read_large_file(filename: str) -> List[str]:
    """BAD: Loads entire file into memory."""
    with open(filename, 'r') as f:
        return [line.strip() for line in f]  # Memory inefficient
```

### Use Built-in Functions

✅ **CORRECT**:
```python
# sum() is optimized
total = sum(numbers)

# any() and all() for boolean checks
has_negative = any(x < 0 for x in numbers)
all_positive = all(x > 0 for x in numbers)

# enumerate() for index + value
for i, value in enumerate(items):
    print(f"{i}: {value}")

# zip() for parallel iteration
for name, age in zip(names, ages):
    print(f"{name} is {age} years old")
```

---

## 🔒 Security Best Practices

### Input Validation

```python
from typing import Union
import re

def validate_email(email: str) -> bool:
    """
    Validate email format.

    Args:
        email: Email address to validate

    Returns:
        True if valid, False otherwise
    """
    pattern = r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$'
    return bool(re.match(pattern, email))

def sanitize_input(user_input: str) -> str:
    """
    Sanitize user input to prevent injection attacks.

    Args:
        user_input: Raw user input

    Returns:
        Sanitized string
    """
    # Remove potentially dangerous characters
    dangerous_chars = ['<', '>', '&', '"', "'", ';', '(', ')', '{', '}']
    result = user_input

    for char in dangerous_chars:
        result = result.replace(char, '')

    return result.strip()
```

### SQL Injection Prevention

✅ **CORRECT** (Parameterized):
```python
import psycopg2

def get_user(conn, email: str) -> Optional[Dict]:
    """Fetch user by email (SQL injection safe)."""
    cursor = conn.cursor()
    cursor.execute(
        "SELECT * FROM users WHERE email = %s",  # Parameterized query
        (email,)
    )
    return cursor.fetchone()
```

❌ **INCORRECT** (Vulnerable):
```python
def get_user_unsafe(conn, email: str):
    """DANGEROUS: Vulnerable to SQL injection."""
    cursor = conn.cursor()
    cursor.execute(f"SELECT * FROM users WHERE email = '{email}'")  # NEVER DO THIS
    return cursor.fetchone()
```

### Environment Variables for Secrets

```python
import os
from typing import Optional

def get_secret(key: str, default: Optional[str] = None) -> str:
    """
    Get secret from environment variable.

    Args:
        key: Environment variable name
        default: Default value if not found

    Returns:
        Secret value

    Raises:
        EnvironmentError: If secret not found and no default provided
    """
    value = os.getenv(key, default)

    if value is None:
        raise EnvironmentError(f"Secret '{key}' not found in environment")

    return value

# Usage
DATABASE_URL = get_secret("DATABASE_URL")
API_KEY = get_secret("API_KEY", default="test-key")
```

---

## 📖 Further Reading

- [PEP 8 Style Guide](https://pep8.org/)
- [Python Type Hints (PEP 484)](https://peps.python.org/pep-0484/)
- [pytest Documentation](https://docs.pytest.org/)
- [mypy Documentation](https://mypy.readthedocs.io/)
- [Black Code Formatter](https://black.readthedocs.io/)
- [Bandit Security Linter](https://bandit.readthedocs.io/)

---

**Maintained by**: AIAD Language Standards Committee
**Enforcement**: Automated quality gates
**Updates**: Monthly review cycle

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
