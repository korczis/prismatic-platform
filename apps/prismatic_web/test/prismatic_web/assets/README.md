# prismatic_web/test/prismatic_web/assets

> Auto-scaffolded by `mix readme.scaffold`. Replace TODO content with real per-directory description.

## 🇨🇿 Účel

Regresní testy pro asset-related JavaScript hooks v `prismatic_web` — primárně D3.js a integrace s rozšířeními prohlížečů (např. MetaMask SES lockdown). Tato vrstva ověřuje, že frontendová grafika v platformě Prismatic zůstává funkční i při konfliktech s `Object.freeze`, MetaMask Snow lockdown a dalšími hardening pattern injekcemi z extension scope.

## Purpose

Browser-asset regression coverage for `prismatic_web`. Specifically tests D3.js compatibility under MetaMask SES lockdown — verifies that platform charts continue rendering when extension-injected `Object.freeze` / lockdown hardening shadows native prototypes.

## Files

| File | Purpose |
|------|---------|
| [`d3_ses_lockdown_regression_test.exs`](./d3_ses_lockdown_regression_test.exs) | Regression test for D3.js MetaMask SES lockdown pattern |

## Related Documentation

- [Browser Compatibility Pattern](../../../../../.claude/modules/core/milestones.md#browser-compatibility--extension-conflicts-d3js-metamask-pattern)
- [App README](../../../README.md)
- [Platform CLAUDE.md](../../../../../CLAUDE.md)

---

*Auto-scaffolded by `mix readme.scaffold`.*
