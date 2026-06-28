# Deployment Documentation Index

> **Quick Navigation** for GitHub Pages deployment documentation
> **Version**: 2.0.0 | **Last Updated**: 2026-06-15

## 📋 Document Map

### 🚀 Start Here (Choose Your Role)

| Role | Start With | Then Read |
|------|-----------|-----------|
| **First Time Setup** | [GITHUB_PAGES_SETUP.md](./GITHUB_PAGES_SETUP.md) | [DEPLOYMENT.md](./DEPLOYMENT.md) |
| **Daily Operations** | [OPERATIONAL_RUNBOOK.md](./OPERATIONAL_RUNBOOK.md) | [POST_DEPLOYMENT_CHECKLIST.md](./POST_DEPLOYMENT_CHECKLIST.md) |
| **Need Quick Answer?** | [DEPLOYMENT_SUMMARY.md](./DEPLOYMENT_SUMMARY.md) | Use Ctrl+F to search |
| **Troubleshooting** | [OPERATIONAL_RUNBOOK.md](./OPERATIONAL_RUNBOOK.md#troubleshooting-guide) | [DEPLOYMENT.md](./DEPLOYMENT.md#troubleshooting) |
| **Emergency!** | [OPERATIONAL_RUNBOOK.md](./OPERATIONAL_RUNBOOK.md#emergency-procedures) | Direct to on-call |

---

## 📚 Full Documentation

### 1. **DEPLOYMENT_SUMMARY.md** (Executive Overview)
**Purpose**: High-level overview of the entire deployment system
**Length**: ~1,500 words | **Read Time**: 5 min
**Contains**:
- What was implemented (checklist)
- Architecture diagram
- Performance metrics
- Key deliverables
- Quick reference checklist

**When to Read**: First time, or need a quick refresh

---

### 2. **GITHUB_PAGES_SETUP.md** (Installation & Configuration)
**Purpose**: Complete setup guide from scratch
**Length**: ~4,500 words | **Read Time**: 20 min
**Contains**:
- Prerequisites checklist
- 7-step setup procedure
- Create deploy repository
- Deploy credentials (PAT + SSH)
- Custom domain configuration
- Initial build & verification
- Configuration files reference
- File structure guide
- Environment variables

**When to Read**: Setting up on new system or account

---

### 3. **DEPLOYMENT.md** (Technical Reference)
**Purpose**: Comprehensive technical documentation
**Length**: ~6,500 words | **Read Time**: 30 min
**Contains**:
- Architecture overview
- Build pipeline breakdown (4 phases)
- 7 build stages with timing
- SEO configuration (robots.txt, sitemap)
- Authentication mechanisms
- Environment variables
- Performance optimization
- Health checks & monitoring
- Rollback procedures
- Troubleshooting guide
- Custom domain setup

**When to Read**: Need technical details or understand the system

---

### 4. **OPERATIONAL_RUNBOOK.md** (Daily Operations)
**Purpose**: Step-by-step procedures for operations team
**Length**: ~5,000 words | **Read Time**: 25 min
**Contains**:
- Daily health check script
- Standard deployment procedure
- Manual deployment steps
- Hotfix deployment workflow
- Monitoring setup
- 3 incident response procedures (SEP 1-3)
- Weekly & monthly maintenance
- 7 troubleshooting scenarios
- Emergency recovery procedures
- Contact & escalation paths

**When to Read**: Daily operations or incident response

---

### 5. **POST_DEPLOYMENT_CHECKLIST.md** (QA Validation)
**Purpose**: Post-deployment verification checklist
**Length**: ~2,500 words | **Read Time**: 15 min
**Contains**:
- Immediate verification (5 min)
- Functional testing (15 min)
- Browser compatibility tests
- SEO element verification
- Content integrity checks
- Responsive design testing
- Performance benchmarks
- Link validation
- Analytics verification
- Rollback verification steps
- Sign-off template

**When to Read**: After each deployment before going live

---

## 🔍 Finding Information by Topic

### Setup & Installation
→ **GITHUB_PAGES_SETUP.md** (complete guide)
- Prerequisites
- 7-step setup
- Deploy credentials
- Custom domain

### Deployment Process
→ **DEPLOYMENT.md** (Build Pipeline section)
- Build stages (7 detailed stages)
- Timing benchmarks
- Performance targets

### Daily Operations
→ **OPERATIONAL_RUNBOOK.md**
- Morning health checks
- Weekly metrics review
- Monthly maintenance tasks

### SEO & Meta Tags
→ **DEPLOYMENT.md** (SEO Configuration section)
- robots.txt setup
- sitemap.xml
- Open Graph tags
- Canonical links

### Performance Tuning
→ **GITHUB_PAGES_SETUP.md** (Performance Tuning section)
- Reduce build time
- Optimize images
- Compress assets
- Lazy load images

### Monitoring & Alerts
→ **OPERATIONAL_RUNBOOK.md** (Monitoring & Health Checks section)
- Build timing trends
- Live site monitoring
- Uptime monitoring setup
- GitHub Actions monitoring

### Incident Response
→ **OPERATIONAL_RUNBOOK.md** (Incident Response section)
- SEP 1: Site Down (P1)
- SEP 2: Broken Links (P2)
- SEP 3: Performance Issues (P3)
- Emergency procedures

### Troubleshooting
→ **OPERATIONAL_RUNBOOK.md** (Troubleshooting Guide section)
- Deploy secret missing
- Zola check failures
- Site shows 404
- CSS styling broken
- GitHub Pages not updating

### Files & Configuration
→ **GITHUB_PAGES_SETUP.md** (Configuration Files section)
- Key configuration files
- Base URL configuration
- File structure reference
- Environment variables

---

## ⚡ Quick Reference Commands

### Trigger Deployment
```bash
gh workflow run deploy-promo.yml --repo korczis/prismatic-platform
```

### Monitor Deployment
```bash
gh run watch --repo korczis/prismatic-platform
```

### Validate After Deploy
```bash
bash sites/promo/scripts/deployment-validation.sh
```

### Quick Health Check
```bash
curl -I https://prismatic-reality-com.github.io/prismatic-promo/
```

### View Recent Deployments
```bash
gh run list --repo korczis/prismatic-platform --workflow deploy-promo.yml --limit 10
```

---

## 🆘 Troubleshooting by Problem

| Problem | Reference | Solution |
|---------|-----------|----------|
| Site down / 404 | OPERATIONAL_RUNBOOK.md #SEP 1 | Check recent deployments, verify GitHub Pages |
| Broken links | OPERATIONAL_RUNBOOK.md #SEP 2 | Run zola check, fix @/path.md references |
| Slow builds | OPERATIONAL_RUNBOOK.md #Slow Build Times | Reduce content, optimize images |
| CSS missing | OPERATIONAL_RUNBOOK.md #Site Loads but Styling Broken | Rebuild TailwindCSS |
| Build fails | OPERATIONAL_RUNBOOK.md #Troubleshooting Guide | Check specific error stage |
| Deploy secret | DEPLOYMENT.md #Authentication | Create PAT or SSH key |
| Custom domain | GITHUB_PAGES_SETUP.md #Step 5 | Configure DNS and GitHub Pages |

---

## 📞 Need Help?

**Q: Where do I start?**
→ Read [DEPLOYMENT_SUMMARY.md](./DEPLOYMENT_SUMMARY.md) (5 min)

**Q: How do I set this up?**
→ Follow [GITHUB_PAGES_SETUP.md](./GITHUB_PAGES_SETUP.md) (20 min)

**Q: How do I operate it daily?**
→ Use [OPERATIONAL_RUNBOOK.md](./OPERATIONAL_RUNBOOK.md) (reference)

**Q: My deployment failed, what do I do?**
→ Check [OPERATIONAL_RUNBOOK.md](./OPERATIONAL_RUNBOOK.md#incident-response)

**Q: I need technical details**
→ Read [DEPLOYMENT.md](./DEPLOYMENT.md) (30 min)

**Q: Is the site working correctly?**
→ Use [POST_DEPLOYMENT_CHECKLIST.md](./POST_DEPLOYMENT_CHECKLIST.md) (15 min)

---

## 📊 Document Statistics

```
Total Documentation: 20,000+ words
├── DEPLOYMENT.md                (6,500 words)
├── OPERATIONAL_RUNBOOK.md       (5,000 words)
├── GITHUB_PAGES_SETUP.md        (4,500 words)
├── POST_DEPLOYMENT_CHECKLIST.md (2,500 words)
├── DEPLOYMENT_SUMMARY.md        (1,500 words)
└── DEPLOYMENT_INDEX.md          (this file)

Scripts & Assets:
├── .github/workflows/deploy-promo.yml
├── sites/promo/scripts/deployment-validation.sh
├── sites/promo/robots.txt
├── sites/promo/public/sitemap.xml
├── sites/promo/public/404.html
└── sites/promo/CNAME
```

---

## 🔗 External Resources

- **GitHub Pages Docs**: https://docs.github.com/en/pages
- **Zola Documentation**: https://www.getzola.org/documentation/
- **Tailwind CSS**: https://tailwindcss.com/
- **Flowbite Components**: https://flowbite.com/
- **GitHub Actions**: https://docs.github.com/en/actions
- **GitHub CLI**: https://cli.github.com/

---

## Version History

| Date | Version | Changes |
|------|---------|---------|
| 2026-06-15 | 2.0.0 | Complete GitHub Pages deployment pipeline |
| 2026-06-02 | 1.0.0 | Initial deploy-promo.yml workflow |

---

**Last Updated**: 2026-06-15
**Status**: Production Ready ✅
**Maintainer**: Prismatic Platform Team

---

## Quick Links

| Document | Purpose | Read Time |
|----------|---------|-----------|
| [DEPLOYMENT_SUMMARY.md](./DEPLOYMENT_SUMMARY.md) | Overview | 5 min |
| [GITHUB_PAGES_SETUP.md](./GITHUB_PAGES_SETUP.md) | Setup | 20 min |
| [DEPLOYMENT.md](./DEPLOYMENT.md) | Technical | 30 min |
| [OPERATIONAL_RUNBOOK.md](./OPERATIONAL_RUNBOOK.md) | Operations | 25 min |
| [POST_DEPLOYMENT_CHECKLIST.md](./POST_DEPLOYMENT_CHECKLIST.md) | QA | 15 min |

**Next**: Pick a document above or [follow the setup guide](./GITHUB_PAGES_SETUP.md)
