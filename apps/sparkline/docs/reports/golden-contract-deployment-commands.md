# GOLDEN CONTRACT DEPLOYMENT - COMMAND SUMMARY

**Mission**: Deploy Golden Contract compliance fixes
**Status**: READY FOR DEPLOYMENT
**Date**: January 17, 2026

## QUICK DEPLOYMENT (COPY-PASTE COMMANDS)

### 1. STAGING DEPLOYMENT

```bash
# Deploy to staging
fly deploy --app sparkline-staging --remote-only

# Verify deployment
fly status --app sparkline-staging

# Run verification script
export JWT_TOKEN="your-staging-jwt-token"
./scripts/verify-golden-contract.sh staging $JWT_TOKEN
```

### 2. PRODUCTION DEPLOYMENT (AFTER STAGING VALIDATION)

```bash
# Deploy to production
fly deploy --app sparkline --remote-only

# Verify deployment
fly status --app sparkline

# Run verification script
export JWT_TOKEN="your-production-jwt-token"
./scripts/verify-golden-contract.sh production $JWT_TOKEN
```

## MANUAL VERIFICATION COMMANDS

### Test 1: Extensions Shape (No Double-Nesting)
```bash
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test"}' | \
  jq '.extensions | keys'
# EXPECT: No "extensions" key within extensions
```

### Test 2: Analysis Traits Structure
```bash
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test"}' | \
  jq '.analysis_traits | keys | sort'
# EXPECT: ["insights", "method", "status", "trait_profile", "virality_scores"]
```

### Test 3: Virality Scores Completeness
```bash
curl -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test"}' | \
  jq '.analysis_traits.virality_scores.modality_scores | length'
# EXPECT: 20+ (should be 25-27 modalities)
```

## ROLLBACK COMMANDS (IF NEEDED)

### Quick Rollback (< 2 minutes)
```bash
# Get previous release
fly releases --app sparkline-staging

# Rollback to previous version
fly deploy --app sparkline-staging --image registry.fly.io/sparkline-staging@sha256:<previous-sha>
```

### Git Rollback
```bash
# Revert the commit
git revert HEAD
git push origin main

# Re-deploy
fly deploy --app sparkline-staging --remote-only
```

## MONITORING COMMANDS

```bash
# Watch logs
fly logs --app sparkline-staging

# Check metrics
fly dashboard metrics --app sparkline-staging

# SSH into container (if needed)
fly ssh console --app sparkline-staging
```

## SUCCESS CRITERIA

All of these must be TRUE:
- ✅ No extensions.extensions double-nesting
- ✅ analysis_traits has 5 required fields
- ✅ virality_scores has 20+ modality fields
- ✅ No 500 errors
- ✅ Response time < 500ms

## TROUBLESHOOTING

### If verification fails:
1. Check logs: `fly logs --app sparkline-staging | grep ERROR`
2. Verify JWT is valid: `curl -H "Authorization: Bearer $JWT_TOKEN" https://api.viral.expert/api/v1/me`
3. Check deployment status: `fly status --app sparkline-staging`

### Common issues:
- **Invalid JWT**: Get fresh token from staging environment
- **Timeout**: Increase curl timeout with `--max-time 30`
- **JSON parsing**: Add `| jq '.'` to see full response

## CONTACT

- **On-Call**: [Your Name]
- **Escalation**: [Team Lead]
- **Slack Channel**: #deployments

---

**Ready to Deploy**: YES
**Risk Level**: LOW
**Estimated Time**: 5-10 minutes per environment

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
