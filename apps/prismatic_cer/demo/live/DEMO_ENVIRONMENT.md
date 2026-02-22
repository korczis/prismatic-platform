# Demo Environment Setup

## Sales Execution Squadron - Live Demo Infrastructure

**Classification**: ARCHER SUPREME Revenue Generation Mission
**Environment**: Production-ready demo with real data

---

## 1. DEMO ENVIRONMENT ACCESS

### Platform URLs

| Environment | URL | Purpose |
|-------------|-----|---------|
| **Demo Platform** | https://prismatic-cer-staging.fly.dev/cer | Live demos |
| **API Endpoint** | https://prismatic-cer-staging.fly.dev/api/cer | API demos |
| **Health Check** | https://prismatic-cer-staging.fly.dev/api/cer/health | Status |

### Demo Credentials

| Role | Username | Password | Access |
|------|----------|----------|--------|
| Sales Demo | demo-sales@prismatic.cz | [SECURE] | Full dashboard |
| Customer Preview | demo-customer@prismatic.cz | [SECURE] | Limited view |
| API Demo | API Key: demo-xxxx | N/A | API access |

---

## 2. DEMO DATA SUBJECTS

### Clean Subjects (Low Risk)

Use these for showing "clean" results:

| Type | Subject | Identifier | Expected Risk | Notes |
|------|---------|------------|---------------|-------|
| Person | Marie Horakova | DOB: 1990-04-12 | Low (15/100) | Clean record |
| Person | Tomas Kral | DOB: 1985-08-23 | Low (22/100) | Minor old case |
| Company | AgroZet Trade a.s. | ICO: 05207321 | Low (18/100) | Clean company |
| Company | TechStart s.r.o. | ICO: [Demo ICO] | Low (25/100) | Clean startup |

### Problem Subjects (High Risk)

Use these for showing risk detection:

| Type | Subject | Identifier | Expected Risk | Findings |
|------|---------|------------|---------------|----------|
| Person | Jan Problemy | DOB: 1975-01-15 | High (72/100) | Insolvency + executions |
| Company | InsolTest s.r.o. | ICO: 27082440 | Critical (85/100) | Active insolvency |
| Company | RiskySupplier s.r.o. | ICO: [Demo ICO] | High (68/100) | Tax unreliable + courts |

### Complex Ownership Subjects

Use for DD Engine demos:

| Company | ICO | Levels | Key Features |
|---------|-----|--------|--------------|
| NET4GAS, s.r.o. | 27260364 | 3+ | Complex holding structure |
| Demo Holding a.s. | [Demo ICO] | 5 | Deep ownership chain |
| EU Subsidiary s.r.o. | [Demo ICO] | 4 | EBR cross-border |

---

## 3. DEMO SCRIPT QUICK REFERENCE

### OSINT Deep Dossier Demo

```bash
# Quick API test
curl -X POST https://prismatic-cer-staging.fly.dev/api/cer/screen \
  -H "Content-Type: application/json" \
  -H "X-API-Key: demo-xxxx" \
  -d '{
    "name": "Marie Horakova",
    "birth_date": "1990-04-12"
  }'
```

**Demo Flow:**
1. Login to dashboard
2. Navigate to "Deep Dossier"
3. Enter "Marie Horakova, 1990-04-12"
4. Show sources checking animation
5. Walk through findings
6. Generate PDF report

### Corporate DD Engine Demo

```bash
# Quick API test
curl -X POST https://prismatic-cer-staging.fly.dev/api/cer/vet \
  -H "Content-Type: application/json" \
  -H "X-API-Key: demo-xxxx" \
  -d '{"ico": "27260364"}'
```

**Demo Flow:**
1. Login to dashboard
2. Navigate to "DD Engine"
3. Enter ICO: 27260364
4. Show ownership chain building
5. Walk through each level
6. Show risk matrix
7. Generate DD report

### CER-lite HR Screening Demo

```bash
# Quick API test
curl -X POST https://prismatic-cer-staging.fly.dev/api/cer/screen \
  -H "Content-Type: application/json" \
  -H "X-API-Key: demo-xxxx" \
  -d '{
    "name": "Tomas Kral",
    "birth_date": "1985-08-23",
    "access_level": "critical"
  }'
```

**Demo Flow:**
1. Login to dashboard
2. Navigate to "HR Screening"
3. Enter employee details
4. Show real-time checks
5. Show CER compliance score
6. Generate audit trail PDF

---

## 4. DEMO TROUBLESHOOTING

### Common Issues

| Issue | Solution |
|-------|----------|
| Slow response | Check internet, use cached demo if needed |
| API timeout | Use shorter demo (5-min), show screenshots |
| Login failure | Use backup credentials |
| No results | Check demo subject details, use known-good |
| PDF generation slow | Pre-generate PDFs before demo |

### Backup Materials

Keep these ready:

- [ ] Pre-generated PDF reports (all products)
- [ ] Screenshots of key screens
- [ ] Recorded demo video (5-min version)
- [ ] One-pager PDF

### Health Check Before Demo

```bash
# Run 5 minutes before demo
curl https://prismatic-cer-staging.fly.dev/api/cer/health

# Expected response
{
  "status": "healthy",
  "version": "2.0.0",
  "services": {
    "screening": "operational",
    "vetting": "operational",
    "monitoring": "operational",
    "reporting": "operational"
  }
}
```

---

## 5. DEMO ENVIRONMENT MAINTENANCE

### Daily Checklist (Demo Days)

- [ ] Verify platform access (9:00 AM)
- [ ] Check demo subjects return expected results
- [ ] Verify PDF generation working
- [ ] Clear any test data from previous demos
- [ ] Check screen sharing setup

### Weekly Maintenance

- [ ] Refresh demo data if needed
- [ ] Update demo credentials if expiring
- [ ] Clear old generated reports
- [ ] Check for platform updates

### Pre-Demo Checklist

**30 minutes before:**
- [ ] Run health check
- [ ] Login and verify access
- [ ] Test one search (quick)
- [ ] Open all needed tabs
- [ ] Have backup materials ready
- [ ] Test screen sharing

**5 minutes before:**
- [ ] Close unnecessary apps
- [ ] Mute notifications
- [ ] Have water ready
- [ ] Open one-pager PDF
- [ ] Have prospect's info visible (company, name, industry)

---

## 6. DEMO PRESENTATION SETUP

### Screen Layout

```
+----------------------------+----------------------------+
|                            |                            |
|    Platform Dashboard      |    Notes/Prospect Info     |
|    (Main demo area)        |    (Hidden from share)     |
|                            |                            |
+----------------------------+----------------------------+
|                                                         |
|              One-pager PDF / Pricing                    |
|              (Ready to share)                           |
|                                                         |
+-----------------------------------------------------------+
```

### Browser Setup

1. **Tab 1**: Platform login (ready to demo)
2. **Tab 2**: One-pager PDF
3. **Tab 3**: Pricing sheet
4. **Tab 4**: Calendar (for booking next steps)

### Share Only:
- Platform dashboard
- One-pager
- Pricing

### Do NOT Share:
- Personal notes
- Other customer data
- Internal Slack/email
- Pricing calculator (share result only)

---

## 7. DEMO DATA RESET

### Before New Demo Session

```elixir
# In IEx console (if needed)
PrismaticCer.Demo.reset()
PrismaticCer.Demo.load_demo_data()
```

### Via API

```bash
curl -X POST https://prismatic-cer-staging.fly.dev/api/cer/demo/reset \
  -H "X-API-Key: admin-xxxx"
```

### Clear Specific Data

```bash
# Clear screening cache
curl -X DELETE https://prismatic-cer-staging.fly.dev/api/cer/cache/screening \
  -H "X-API-Key: admin-xxxx"

# Clear vetting cache
curl -X DELETE https://prismatic-cer-staging.fly.dev/api/cer/cache/vetting \
  -H "X-API-Key: admin-xxxx"
```

---

## 8. RECORDING DEMOS

### For Async Demos

If prospect can't attend live:

1. Record using Loom/similar
2. Keep to 5-7 minutes max
3. Include:
   - Quick intro (30 sec)
   - One demo scenario (4-5 min)
   - Call to action (30 sec)
4. Send with:
   - One-pager attached
   - Pilot offer
   - Calendly link

### Recording Best Practices

- Use consistent demo data
- Script your voiceover
- Edit out mistakes
- Add captions if possible
- End with clear CTA

---

## 9. DEMO ANALYTICS

### Track Per Demo

| Metric | Target | Track |
|--------|--------|-------|
| Demo duration | 15 min | Manual |
| Questions asked | 3+ | Manual |
| Objections raised | Note all | Manual |
| Interest level (1-5) | 4+ | Manual |
| Next step agreed | Y/N | Manual |
| Pilot discussed | Y/N | Manual |

### Post-Demo Actions

Within 1 hour:
- [ ] Send thank you email
- [ ] Attach one-pager + demo recording (if any)
- [ ] Attach pilot proposal if interest = 4+
- [ ] Update CRM/tracking sheet
- [ ] Book follow-up if not done

---

## 10. EMERGENCY CONTACTS

| Issue | Contact | Method |
|-------|---------|--------|
| Platform down | tech@prismatic.cz | Slack first |
| Access issues | [Admin name] | Phone |
| Demo support | [Sales lead] | Slack |
| Customer escalation | [Manager] | Phone |

---

*Demo Environment Guide v1.0*
*ARCHER SUPREME Sales Execution Squadron*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
