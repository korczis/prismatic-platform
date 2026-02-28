# Welcome Credits Bug Audit

**Date**: 2026-01-19
**Issue**: Nový uživatel `linh+4@futuretics.com` dostal 200 kreditů místo 2 kreditů
**Environment**: sparkline-staging (api.viral.expert)
**Severity**: HIGH - 100x více kreditů než bylo zamýšleno

---

## 🔍 Root Cause Analysis

### Problém

Soubor `lib/sparkline/billing/welcome_credits.ex` má následující konfiguraci:

```elixir
@default_amount_cents 200
@default_enabled true
```

**Řádek 38**: `@default_amount_cents 200`
**Řádek 148**: Komentář říká "Default: 200 cents (2.00 credits)"

### Očekávané chování
- 200 centů = $2.00 = **2 kredity**

### Skutečné chování
- Hodnota 200 se přidá **přímo jako kredity** (ne jako centy)
- Uživatel dostane **200 kreditů** místo 2 kreditů

### Důvod

V `welcome_credits.ex:165`:
```elixir
Decimal.new(amount_cents)
```

Tato hodnota se pak předá do `CreditLedgerRepository.add_credit/4`, který ji přidá **přímo k balance** bez konverze:

```elixir
# credit_ledger_repository.ex:61
new_balance = Decimal.add(current_balance, amount)
```

**Systém nepoužívá centy** - všude se pracuje s celými kredity jako jednotkou. Název proměnné `amount_cents` je **matoucí a nesprávný**.

---

## 📊 Evidence

### Kód Evidence

**File**: `lib/sparkline/billing/welcome_credits.ex`

| Řádek | Kód | Problém |
|-------|-----|---------|
| 38 | `@default_amount_cents 200` | Hodnota 200 je moc vysoká |
| 13 | `amount_cents: 200` | Dokumentace říká 200 centů |
| 148 | "Default: 200 cents (2.00 credits)" | Komentář předpokládá konverzi |
| 165 | `Decimal.new(amount_cents)` | Žádná konverze z centů na dolary |

### Database Schema

```elixir
# credit_transaction.ex:41
field :amount, :decimal
```

Schema ukládá `amount` jako decimal - **bez jednotek**. Konvence v celém systému je, že `amount` = počet kreditů (ne centů).

### Test Evidence

Všechny testy v `test/sparkline/billing/welcome_credits_test.exs` předpokládají, že výchozí hodnota je **200 kreditů**:

```elixir
# Testy kontrolují assert balance == Decimal.new(200)
# Ne assert balance == Decimal.new(2)
```

Testy jsou napsané podle **skutečného chování** (200 kreditů), ne podle **zamýšleného chování** (2 kredity).

---

## ✅ Řešení

### Fix #1: Opravit výchozí hodnotu (DOPORUČENO)

```diff
- @default_amount_cents 200
+ @default_amount_credits 2
```

### Fix #2: Aktualizovat dokumentaci

```diff
- ## Configuration
-
- Application config:
-     config :sparkline, Sparkline.Billing.WelcomeCredits,
-       enabled: true,
-       amount_cents: 200
-
- Environment variables:
-     WELCOME_CREDITS_ENABLED=true|false
-     WELCOME_CREDITS_AMOUNT=200

+ ## Configuration
+
+ Application config:
+     config :sparkline, Sparkline.Billing.WelcomeCredits,
+       enabled: true,
+       amount: 2  # kredity (ne centy)
+
+ Environment variables:
+     WELCOME_CREDITS_ENABLED=true|false
+     WELCOME_CREDITS_AMOUNT=2  # kredity (ne centy)
```

### Fix #3: Přejmenovat funkci

```diff
- def welcome_amount do
+ def welcome_amount_credits do
   amount_cents =
     case System.get_env("WELCOME_CREDITS_AMOUNT") do
```

### Fix #4: Aktualizovat komentáře

```diff
- # Default: 200 cents (2.00 credits)
+ # Default: 2 credits
```

---

## 🚨 Impact Analysis

### Staging Environment

- **Počet ovlivněných uživatelů**: Minimálně 1 (linh+4@futuretics.com)
- **Finanční dopad**: 198 kreditů navíc = ~$198 ztráta (pokud 1 kredit = $1)
- **Možnost exploitace**: Ano - kdokoliv může vytvořit účet a získat 200 kreditů zdarma

### Production Environment

**CRITICAL**: Pokud je stejná konfigurace v produkci, každý nový uživatel dostává **100x více kreditů**!

```bash
# KONTROLA POTŘEBNÁ:
fly secrets list -a sparkline-prod
# Hledat WELCOME_CREDITS_AMOUNT
```

---

## 📋 Action Items

### Immediate (P0)
- [ ] **HOTFIX**: Změnit `@default_amount_cents 200` → `2` v `welcome_credits.ex`
- [ ] **VERIFY**: Zkontrolovat production secrets pro `WELCOME_CREDITS_AMOUNT`
- [ ] **AUDIT**: Spočítat celkový počet ovlivněných uživatelů v staging/prod
- [ ] **ROLLBACK**: Zvážit manuální debit 198 kreditů z účtu `linh+4@futuretics.com`

### Short-term (P1)
- [ ] **REFACTOR**: Přejmenovat všechny `amount_cents` → `amount_credits`
- [ ] **TESTS**: Aktualizovat testy aby kontrolovaly 2 kredity (ne 200)
- [ ] **DOCS**: Aktualizovat dokumentaci a komentáře

### Long-term (P2)
- [ ] **TYPE SAFETY**: Zvážit vytvoření `Credits` type s explicitními jednotkami
- [ ] **MONITORING**: Přidat alert když uživatel dostane > 10 welcome kreditů
- [ ] **VALIDATION**: Přidat validation že welcome amount je "rozumná" hodnota (1-10)

---

## 🔒 Prevention

### Code Review Checklist
- [ ] Názvy proměnných musí odpovídat skutečným jednotkám
- [ ] Komentáře musí odpovídat skutečnému chování
- [ ] Testy musí kontrolovat business requirements (ne jen implementaci)

### Type Safety
Zvážit:
```elixir
defmodule Sparkline.Billing.Credits do
  @type t :: %__MODULE__{amount: Decimal.t(), currency: :USD}
  defstruct [:amount, :currency]
end
```

---

## 📝 Summary

| Položka | Hodnota |
|---------|---------|
| **Bug Type** | Configuration/Naming Mismatch |
| **Severity** | HIGH |
| **Impact** | 100x kredit inflation |
| **Root Cause** | Nesprávný název proměnné + chybějící konverze |
| **Fix Complexity** | LOW (změna 1 řádku) |
| **Risk** | MEDIUM (může ovlivnit všechny nové registrace) |

**Recommendation**: Deploy hotfix okamžitě do staging, pak po ověření do production.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
