# HAWKEYE Development Checklist

## Session Start
- [ ] Source aliases: `source .hawkeye_aliases`
- [ ] Check system status: `hawkeye_status()`
- [ ] Pull latest changes: `git pull origin main`
- [ ] Install dependencies: `mix deps.get`
- [ ] Compile with checks: `mix compile --warnings-as-errors`
- [ ] Reset database: `mix hawkeye.dev.reset`
- [ ] Seed test users: `mix hawkeye.seed_test_user`
- [ ] Run quick smoke test: `mix hawkeye.smoke`

## Development Tasks
- [ ] Feature branch created: `git checkout -b hawkeye/feature-name`
- [ ] Mix task tested locally
- [ ] LiveView component verified
- [ ] Authentication flow checked
- [ ] Email verification tested
- [ ] Landing page functionality confirmed
- [ ] Error handling verified
- [ ] Logging statements added

## Quality Checks
- [ ] Code formatted: `mix format`
- [ ] Credo passing: `mix credo --strict`
- [ ] Dialyzer clean: `mix dialyzer`
- [ ] Tests passing: `mix test test/hawkeye/`
- [ ] Coverage adequate: `mix test --cover`
- [ ] Quality gates passing: `mix quality.gates`

## Testing
- [ ] Unit tests written/updated
- [ ] Integration tests passing
- [ ] Smoke tests passing: `mix hawkeye.smoke`
- [ ] Isolation verified: `mix hawkeye.isolation.verify`
- [ ] Full verification: `mix hawkeye.verify`
- [ ] Manual testing completed
- [ ] Browser testing (Chrome/Firefox/Safari)

## Pre-Commit
- [ ] All tests passing
- [ ] Documentation updated
- [ ] CHANGELOG.md entry added (if applicable)
- [ ] Session context saved
- [ ] Git status clean: `git status`
- [ ] Commit message follows convention

## Deployment
- [ ] Staging deployed and tested
- [ ] Production checklist reviewed
- [ ] Database migrations reviewed
- [ ] Environment variables checked
- [ ] Monitoring alerts configured
- [ ] Rollback plan documented

## Session End
- [ ] Work committed: `git commit -m "feat(hawkeye): ..."`
- [ ] Branch pushed: `git push origin hawkeye/feature-name`
- [ ] PR created with description
- [ ] Session notes saved: `.claude/session-context/`
- [ ] Todo items updated
- [ ] Next steps documented

## Quick Commands Reference
```bash
# Start development
hawkeye_start()

# Quick verification
hawkeye_check()

# Full test suite
hawkeye_test_all()

# Status report
hawkeye_status()

# Emergency reset
hawkeye_emergency_reset()
```

## Troubleshooting Checklist
- [ ] Check logs: `tail -f /tmp/hawkeye_*.log`
- [ ] Verify database connection: `mix ecto.migrate`
- [ ] Check MCP state: `ls priv/mcp_state_store.dets`
- [ ] Verify environment variables: `env | grep HAWKEYE`
- [ ] Clear build cache: `rm -rf _build deps`
- [ ] Restart IEx session if needed
- [ ] Check port availability: `lsof -i :4000`

## Notes Section
_Add session-specific notes here:_

---

**Session Date**: _____________________
**Developer**: _______________________
**Focus Area**: ______________________

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
