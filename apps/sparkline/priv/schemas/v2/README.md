# SPARKLINE API v2 Schemas

**Status**: DRAFT (NOT YET FROZEN)
**Version**: 2.0.0-draft
**Target Release**: 2026-06-01

---

## Overview

This directory contains the draft JSON Schema definitions for SPARKLINE API v2.0.

## Schema Status

| Schema | Status | Based On |
|--------|--------|----------|
| billing.schema.json | PLANNED | v1.0.0 + v2 enhancements |
| credits.schema.json | PLANNED | v1.0.0 + v2 enhancements |
| webhooks.schema.json | PLANNED | v1.0.0 + v2 envelope |

## V2 Enhancements Over V1

### Breaking Changes

1. **Error Response Format**
   - Added `trace_id` field (required)
   - Added `documentation_url` field (optional)
   - `details` structure standardized

2. **Pagination**
   - All list endpoints use cursor-based pagination
   - Consistent `pagination` wrapper

3. **Webhook Envelope**
   - Enhanced header structure
   - Delivery metadata

### Non-Breaking Additions

1. Rate limit headers
2. Request ID in responses
3. Additional filtering/sorting options

## Migration

See `/docs/api_versioning_v2_proposal.md` for:
- Complete migration timeline
- Breaking change details
- Implementation tasks

## Freeze Schedule

- **Draft**: 2026-01-28 to 2026-05-01
- **Review**: 2026-05-01 to 2026-05-15
- **Freeze**: 2026-06-01 (Target GA)

---

*Strategic Command - SPARKLINE NEXT (MS-52)*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
