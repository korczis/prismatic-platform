# Perimeter Endpoint Matrix

## API Endpoint Status

| Method | Path | In OpenAPI? | Auth Required? | Works? | Response Shape | Notes |
|--------|------|-------------|----------------|--------|----------------|-------|
| GET | /health | Yes (EVID-006) | No | PASS (EVID-003) | `{status, timestamp, service, database}` | Returns 200 OK with health status |
| GET | /api/perimeter/docs | No | No | PASS (EVID-017) | HTML | Returns swagger docs HTML page |
| GET | /api/perimeter/openapi.json | No | No | PASS (EVID-005) | OpenAPI JSON spec | Returns OpenAPI specification |
| GET | /api/perimeter/openapi | No | No | Unknown | Unknown | Render spec endpoint (not tested) |
| GET | /api/perimeter/swagger | No | No | PASS (EVID-007) | HTML | SwaggerUI interface |
| GET | /api/perimeter/swaggerui | No | No | PASS (EVID-007) | HTML | SwaggerUI interface (alias) |
| GET | /api/v1/health | No | N/A | FAIL (EVID-004) | 404 error page | Route does not exist |
| POST | /api/v1/asset-discovery | No | N/A | FAIL (EVID-008) | 404 error page | Phase 2 not enabled |
| GET | /api/v1/asset-discovery/:id | No | N/A | FAIL | 404 error page | Phase 2 not enabled |
| POST | /api/v1/discovery | No | N/A | FAIL (EVID-018) | 404 error page | Phase 2 not enabled |
| GET | /api/v1/discovery/:id | No | N/A | FAIL | 404 error page | Phase 2 not enabled |
| POST | /api/v1/security-ratings | No | N/A | FAIL | 404 error page | Phase 3 not enabled |
| GET | /api/v1/security-ratings/:domain | No | N/A | FAIL | 404 error page | Phase 3 not enabled |
| GET | /api/v1/discoveries | No | N/A | FAIL | 404 error page | Phase 4 not enabled |
| POST | /api/v1/compliance | No | N/A | FAIL | 404 error page | Phase 4 not enabled |
| GET | /api/v1/compliance/:id | No | N/A | FAIL | 404 error page | Phase 4 not enabled |
| POST | /api/v1/risk-score | No | N/A | FAIL | 404 error page | Phase 4 not enabled |
| GET | /api/v1/vulnerabilities | No | N/A | FAIL | 404 error page | Phase 4 not enabled |
| GET | /api/v1/vulnerabilities/:id | No | N/A | FAIL | 404 error page | Phase 4 not enabled |

## Summary

- **Total Endpoints Defined in Router**: 19 (6 always enabled + 13 phase-conditional)
- **Endpoints in OpenAPI**: 1 (only /health)
- **Working Endpoints**: 6 (all documentation/health endpoints)
- **Failed Endpoints**: 13 (all business logic endpoints requiring phases 2-5)
- **Phase Status**: Only Phase 1 is enabled (health check only)

## Evidence Reference

- Router definition: `apps/prismatic_perimeter_web/lib/perimeter_web/router.ex`
- Phase Guard: `apps/prismatic_perimeter_web/lib/perimeter_web/phase_guard.ex`
- Available routes shown in 404 errors: EVID-009

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
