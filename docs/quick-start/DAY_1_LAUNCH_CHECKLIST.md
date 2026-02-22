# 🚀 DAY 1 LAUNCH CHECKLIST
## M&A Quick Scan - Ready to Execute

**Print this document and check off each item as you complete it.**

---

## ⏰ TIME BUDGET: 8 HOURS

| Time Block | Duration | Tasks | Status |
|------------|----------|-------|--------|
| **Morning Setup** | 08:00-12:00 (4h) | Infrastructure & Tools | [ ] |
| **Afternoon Content** | 13:00-16:00 (3h) | Demo Prep & Research | [ ] |
| **Evening Validation** | 17:00-18:00 (1h) | Final Testing & Prep | [ ] |

---

## MORNING: INFRASTRUCTURE SETUP (08:00-12:00)

### Block 1: CRM Configuration (08:00-10:00) - 2 hours

**[ ] Step 1.1: Choose CRM Platform (15 min)**
- Option A: **Airtable** (Recommended for solo operator)
  - URL: https://airtable.com/
  - Plan: Free tier (sufficient for 100 leads)
  - Why: Easy to customize, visual pipeline
- Option B: **Pipedrive**
  - URL: https://www.pipedrive.com/
  - Plan: 14-day trial, then €12.50/month
  - Why: Built for sales, better automation
- **Decision:** [ ] Airtable [ ] Pipedrive [ ] Other: _________

**[ ] Step 1.2: Create Workspace & Tables (45 min)**

**Table 1: Leads**
```
Fields to create:
- Name (Text) - Contact person name
- Company (Text) - Company name
- Title (Text) - Job title (e.g., "Partner", "Managing Director")
- LinkedIn (URL) - LinkedIn profile URL
- Email (Email) - Contact email
- Phone (Phone) - Contact phone
- Source (Single Select) - Options: LinkedIn, Email, Referral, Event
- Stage (Single Select) - Options: Identified, Contacted, Replied, Demo Scheduled, Demo Completed, Pilot, Paid, Delivered, Won, Lost
- First Contact Date (Date) - When first reached out
- Last Activity (Date) - Most recent interaction
- Notes (Long Text) - Call notes, objections, preferences
```

**Table 2: Deals**
```
Fields to create:
- Lead (Link to Leads table)
- Target Company (Text) - M&A target they're investigating
- IČO (Text) - Czech company registration number
- Value (Currency) - Deal value (default €1,500)
- Stage (Single Select) - Same as Leads table
- Payment 50% Received (Checkbox)
- Payment 100% Received (Checkbox)
- Report Delivered (Checkbox)
- Walkthrough Completed (Checkbox)
```

**Table 3: Activities**
```
Fields to create:
- Lead (Link to Leads table)
- Type (Single Select) - Options: LinkedIn DM, Email, Call, Demo, Meeting
- Date (Date)
- Notes (Long Text)
```

**[ ] Step 1.3: Create Pipeline Views (30 min)**
- **Active Pipeline:** Filter Stage IN [Contacted, Replied, Demo Scheduled, Demo Completed, Pilot, Paid]
- **This Week's Demos:** Filter Stage = "Demo Scheduled", Demo Date = This Week
- **Payment Pending:** Filter Stage = "Pilot", Payment 50% Received = Unchecked
- **Delivered Awaiting Payment:** Filter Stage = "Delivered", Payment 100% Received = Unchecked

**[ ] Step 1.4: Import First 100 Prospects (30 min)**

**Prospect Sources:**
1. **LinkedIn Sales Navigator** (if you have access)
   - Search: "Private Equity" OR "Venture Capital" OR "M&A" in Czech Republic
   - Filters: Partner/Managing Director level
   - Export to CSV, import to Airtable

2. **Manual LinkedIn Search** (if no Sales Navigator)
   - Search LinkedIn: "Private Equity Partner Prague"
   - Copy 100 profiles to spreadsheet: Name, Company, LinkedIn URL, Title
   - Import CSV to Airtable

3. **Company Websites:**
   - Visit PE/VC firm websites (see VYMRDANY_VYPICENKY.md for list)
   - Team pages → Copy partner names
   - Import to Airtable

**Priority Targets (from validation):**
```
Tier 1 (25 prospects):
- Credo Ventures
- Rockaway Capital
- Genesis Capital
- ESPIRA Investments
- Jet Investment

Tier 2 (25 prospects):
- Nation1 VC
- Reflex Capital
- Depo Ventures
- Presto Ventures
- Miton

Tier 3 (25 prospects):
- Productboard (Corp Dev team)
- Mews Systems
- Rohlik Group
- UiPath CEE
- Kiwi.com

Tier 4 (25 prospects):
- Oaklins Czech
- Patria Corporate Finance
- CORPIN
- Grant Thornton
- Mazars
```

**[ ] Verification:** CRM has 100 leads with Stage = "Identified"

---

### Block 2: Payment & Scheduling (10:00-11:00) - 1 hour

**[ ] Step 2.1: Stripe Account Setup (30 min)**

1. **Create Stripe Account:**
   - URL: https://stripe.com/
   - Account type: Business (Sole Proprietor or S.R.O.)
   - Country: Czech Republic
   - Complete verification (may take 24-48h, but you can test immediately)

2. **Create Product:**
   - Navigate to: Products → Create Product
   - Name: "M&A Quick Scan - 50% Upfront Payment"
   - Price: €907.50 (includes 21% VAT)
   - Billing: One-time
   - Save

3. **Generate Payment Link:**
   - Click product → "Create payment link"
   - Copy URL (format: https://buy.stripe.com/XXXXX)
   - Test: Open in incognito window, verify it loads
   - Use test card: 4242 4242 4242 4242, any future expiry

4. **Create Invoice Template:**
   - Navigate to: Settings → Invoice Template
   - Upload logo (Prismatic logo)
   - Company info: Prismatic Intelligence Platform, [Address], IČO: [NUMBER]
   - Invoice numbering: QS-2025-0001

**[ ] Step 2.2: Calendly Setup (30 min)**

1. **Create Calendly Account:**
   - URL: https://calendly.com/
   - Plan: Free (sufficient for demos)

2. **Create Event Type:**
   - Name: "M&A Quick Scan - Demo Call"
   - Duration: 30 minutes (7 min demo + buffer)
   - Location: Zoom (integrate with your Zoom account)
   - Availability: Mon-Fri, 2:00 PM - 5:00 PM
   - Buffer: 15 minutes between meetings

3. **Customization:**
   - Add questions:
     - "What company are you currently evaluating for M&A?" (required)
     - "What's your primary concern about this target?" (optional)
   - Confirmation page: "Looking forward to showing you Quick Scan demo!"
   - Email notifications: On (for both parties)

4. **Test:**
   - Copy your Calendly link (format: https://calendly.com/yourname/demo)
   - Book test appointment
   - Verify Zoom link auto-generates

**[ ] Verification:**
- [ ] Stripe test payment completed successfully
- [ ] Calendly test booking created Zoom link
- [ ] Both tools connected to your email

---

### Block 3: Email Templates (11:00-12:00) - 1 hour

**[ ] Step 3.1: Save Templates in Gmail/Outlook (30 min)**

**Gmail Instructions:**
1. Compose new email
2. Write template (see below)
3. Click three dots → Templates → Save draft as template → Save as new template
4. Name template: "Quick Scan - [Template Name]"

**Outlook Instructions:**
1. Compose new email
2. Write template
3. File → Save As → Outlook Template (.oft)
4. Save to folder: Quick Scan Templates

**[ ] Template 1: LinkedIn DM (Copy/Paste)**
```
Subject: N/A (Direct Message)

Čau [JMÉNO],

vidím, že [SPECIFIC OBSERVATION - e.g., recent deal or investment].

Děláme 48h M&A Quick Scan - red flag screening před full DD. €1.500 fix.

Pošlu demo?

[VAŠE JMÉNO]
Prismatic Intelligence Platform
```

**[ ] Template 2: Cold Email**
```
Subject: 48h M&A Quick Scan – red flags, €1.500

Dobrý den [JMÉNO],

jsem [VAŠE JMÉNO] z Prismatic Intelligence Platform. Děláme 48hodinové M&A Quick Scany – rychlý screening akvizičních targetů.

CO DODÁME:
• PDF report s 2-3 critical red flags
• Legal signals: rejstřík, insolvence, spory
• Reputation & media: sentiment, management
• Tech snapshot: infrastruktura, security
• Všechny claims s ověřitelnými zdroji

FIX CENA: €1.500 | DODÁNÍ: 48 hodin

Pošlu 7-minutové demo?

[VAŠE JMÉNO]
[Phone] | [Email] | [LinkedIn]
```

**[ ] Template 3: SOW Delivery (After Demo)**
```
Subject: M&A Quick Scan - SOW + Invoice [COMPANY NAME]

Dobrý den [JMÉNO],

díky za demo call! Jak slíbeno:

1. **SOW:** [Attachment]
2. **Invoice (50% Upfront):** €907.50 incl. VAT
   - Credit Card: [STRIPE LINK]
   - Bank Transfer: Details in invoice
3. **Walkthrough Call:** [CALENDLY LINK] - book slot 48h from payment

**Target:** [COMPANY NAME, IČO if known]

Začneme hned po platbě.

[VAŠE JMÉNO]
```

**[ ] Template 4: Payment Reminder (+24h)**
```
Subject: Re: M&A Quick Scan - Payment Pending

Čau [JMÉNO],

jen kontroluji - dostali jste SOW + invoice včera?

Payment link: [STRIPE LINK]

Slot držíme do zítřka.

Díky,
[JMÉNO]
```

**[ ] Template 5: Report Delivery**
```
Subject: Quick Scan Delivered - [TARGET COMPANY]

Dobrý den [JMÉNO],

Quick Scan hotový! 🎯

**Deliverables:**
1. PDF Report: [Attachment] - 18 pages, 3 red flags
2. Dashboard: [LINK] (optional)

**Walkthrough:** [DATE/TIME] - [ZOOM LINK]

**Final Payment:** €907.50 - [STRIPE LINK] - Due within 7 days

Těším se na call!
[JMÉNO]
```

**[ ] Step 3.2: Create Email Signature (15 min)**
```
[VAŠE JMÉNO]
Founder & Lead Analyst
Prismatic Intelligence Platform

M&A Quick Scan: 48h Due Diligence for €1,500
📧 [email@prismatic.cz]
📱 [+420 XXX XXX XXX]
🔗 [LinkedIn profile URL]
🌐 [prismatic.cz or demo page URL]
```

**[ ] Step 3.3: Test Email Flow (15 min)**
- Send test email to yourself using Template 2
- Verify signature appears correctly
- Check: No formatting issues, links work
- Mobile preview: Open on phone, ensure readability

**[ ] Verification:**
- [ ] 5 email templates saved and tested
- [ ] Email signature professional and complete
- [ ] Templates load in <5 seconds (quick access)

---

## AFTERNOON: CONTENT & DEMO PREP (13:00-16:00)

### Block 4: Demo Target Research (13:00-15:00) - 2 hours

**[ ] Step 4.1: Select 3 Demo Targets (15 min)**

**Target 1: REDACTED (Already Researched) ✅**
- File: `/tmp/reports/REDACTED-ma-quick-scan-2025-10-04.md`
- Use this for: First 5-10 demos (proven red flags)

**Target 2: Czech Fintech/PropTech (Research Required)**
- Options: Twisto, Fondee, Portu, Zonky
- Choose: [ ] ___________________________

**Target 3: Czech SaaS/Tech Company (Research Required)**
- Options: Keboola, Productboard competitor, GoodData spin-off
- Choose: [ ] ___________________________

**[ ] Step 4.2: Research Target 2 (45 min)**

**Quick Research Checklist:**
1. **ARES.gov.cz Search:**
   - [ ] Company name found
   - [ ] IČO noted: _______________
   - [ ] Status: Active/Inactive?
   - [ ] Screenshot saved

2. **justice.cz Search:**
   - [ ] Ownership structure identified
   - [ ] Recent changes? (Yes/No)
   - [ ] Screenshot saved

3. **Google News:**
   - Search: "[COMPANY NAME]" + "scandal OR lawsuit OR controversy"
   - [ ] 2-3 articles found
   - [ ] Sentiment: Positive/Neutral/Negative?
   - [ ] Best article URL: _______________________

4. **Identify 2 Red Flags:**
   - Red Flag 1: ________________________________
   - Red Flag 2: ________________________________

**[ ] Step 4.3: Research Target 3 (45 min)**
- Repeat same process as Target 2
- Save screenshots in `/tmp/demo-targets/[COMPANY-NAME]/`

**[ ] Step 4.4: Organize Demo Materials (15 min)**

**Create Folder Structure:**
```
/tmp/demo-targets/
├── REDACTED/
│   ├── screenshot-justice.png
│   ├── screenshot-news.png
│   └── notes.txt
├── [target-2]/
│   ├── screenshot-justice.png
│   ├── screenshot-news.png
│   └── notes.txt
└── [target-3]/
    ├── screenshot-justice.png
    ├── screenshot-news.png
    └── notes.txt
```

**[ ] Create Browser Bookmarks:**
- Bookmark folder: "Quick Scan Demos"
  - [ ] ARES.gov.cz with Target 1 pre-searched
  - [ ] justice.cz with Target 1 company name
  - [ ] Google News article for Target 1
  - [ ] Repeat for Targets 2 & 3

---

### Block 5: Demo Rehearsal (15:00-16:00) - 1 hour

**[ ] Step 5.1: Set Up Demo Environment (15 min)**

**Physical Setup:**
- [ ] Dual monitor (if available) - script on 2nd screen
- [ ] Clean desktop background (professional)
- [ ] Close unnecessary apps/tabs
- [ ] Webcam positioned correctly (eye level)
- [ ] Lighting check (face visible, not backlit)
- [ ] Microphone test (clear audio)

**Software Setup:**
- [ ] Zoom installed and tested
- [ ] Screen sharing tested (Share entire screen, not window)
- [ ] Demo script open: `/docs/sales/7-minute-demo-script.md`
- [ ] Timer visible (stopwatch or phone)
- [ ] Browser tabs in order:
  1. Prismatic logo slide (or blank professional page)
  2. justice.cz with Target 1
  3. Google News article
  4. PDF report (if showing, otherwise skip)

**[ ] Step 5.2: Practice Demo #1 (20 min)**

**Record Yourself:**
1. Start Zoom meeting (just you)
2. Click "Record" (local recording)
3. Deliver full 7-minute demo to camera
4. Use Target 1 (REDACTED) for practice
5. Stop recording

**[ ] Step 5.3: Watch Playback & Critique (15 min)**

**Self-Review Checklist:**
- [ ] Timing: Under 7 minutes? (If not, where to cut?)
- [ ] Energy: Confident and enthusiastic?
- [ ] Pacing: Speaking too fast/slow?
- [ ] Red flags: Shocking enough?
- [ ] Close: Clear CTA? ("Want slot this week?")
- [ ] Filler words: Minimize "um", "uh", "like"
- [ ] Technical: Screen share smooth? Audio clear?

**Notes for Improvement:**
1. ________________________________________________
2. ________________________________________________
3. ________________________________________________

**[ ] Step 5.4: Practice Demo #2 (10 min)**
- Incorporate improvements from review
- Aim for 6 minutes 30 seconds (leave buffer)
- Don't record (just practice)

**[ ] Verification:**
- [ ] Demo delivered in <7 minutes
- [ ] Red flags are compelling
- [ ] Close is confident and direct
- [ ] Ready to deliver live tomorrow

---

## EVENING: FINAL VALIDATION (17:00-18:00)

### Block 6: End-to-End Testing (17:00-17:45) - 45 min

**[ ] Step 6.1: Test Full Client Flow (30 min)**

**Simulate Client Journey:**
1. **Outreach:**
   - [ ] Open CRM, find test lead
   - [ ] Send yourself LinkedIn DM template (check timing)
   - [ ] Send yourself cold email template
   - [ ] Time check: <2 minutes per message?

2. **Demo Booking:**
   - [ ] Click your Calendly link
   - [ ] Book fake demo appointment
   - [ ] Verify: Zoom link auto-generated in email?
   - [ ] Verify: Reminder emails scheduled?

3. **Demo Delivery:**
   - [ ] Join Zoom meeting (test link)
   - [ ] Share screen
   - [ ] Navigate through demo tabs (justice.cz → news → close)
   - [ ] Time: <7 minutes?

4. **Post-Demo:**
   - [ ] Open SOW template
   - [ ] Fill in test client info (5 minutes max)
   - [ ] Export to PDF
   - [ ] Attach to email template #3
   - [ ] Include Stripe payment link
   - [ ] Send to yourself

5. **Payment:**
   - [ ] Click Stripe link from email
   - [ ] Test transaction (use test card: 4242 4242 4242 4242)
   - [ ] Verify: Payment confirmation received?

**Issues Found:**
1. ________________________________________________
2. ________________________________________________

**Fixes Applied:**
1. ________________________________________________
2. ________________________________________________

**[ ] Step 6.2: Speed Test (15 min)**

**Measure Response Times:**
- [ ] CRM: Load leads list (<5 sec?)
- [ ] Email template: Load and send (<1 min?)
- [ ] Demo: Launch Zoom and screen share (<30 sec?)
- [ ] SOW: Fill and export PDF (<5 min?)
- [ ] Stripe: Generate payment link (<1 min?)

**If any >Target, optimize before Day 2**

---

### Block 7: Tomorrow Preparation (17:45-18:00) - 15 min

**[ ] Step 7.1: Queue First 50 Outreach Prospects (10 min)**

**In CRM:**
- [ ] Filter: Stage = "Identified", Tier = 1
- [ ] Select top 50 leads (PE/VC partners)
- [ ] For each, draft personalized first sentence:
  - Research LinkedIn profile (30 seconds)
  - Find: Recent post, article, investment
  - Write: "Vidím, že [SPECIFIC THING]..."
  - Save in Notes field

**Example:**
```
Lead: Jan Novák, Partner @ Credo Ventures
LinkedIn: Recently posted about AI startup investment
Personalization: "Vidím, že jste investovali do AI startupu. ..."
```

**[ ] Step 7.2: Set Calendar for Day 2 (5 min)**

**Block Time:**
- [ ] 08:00-10:00: LinkedIn DM blitz (FOCUS TIME - no interruptions)
- [ ] 10:00-12:00: Cold emails + reply monitoring
- [ ] 13:00-17:00: Demos (if any scheduled) + follow-ups
- [ ] 17:00-18:00: CRM update + Day 3 prep

**Reminders:**
- [ ] Set alarm: 07:45 AM (start on time)
- [ ] Note: "50 DMs today, no exceptions"

---

## FINAL CHECKLIST: PRE-FLIGHT

**Infrastructure ✅**
- [ ] CRM operational with 100 leads
- [ ] Stripe payment links working
- [ ] Calendly integrated with Zoom
- [ ] Email templates saved (5 total)
- [ ] Professional email signature

**Content ✅**
- [ ] 3 demo targets researched
- [ ] Screenshots saved for each
- [ ] 2 red flags identified per target
- [ ] Browser bookmarks organized

**Skills ✅**
- [ ] Demo rehearsed 2x
- [ ] Timing under 7 minutes
- [ ] Red flags presentation smooth
- [ ] Close confident and direct

**Prep ✅**
- [ ] First 50 prospects queued in CRM
- [ ] Personalized first sentences drafted
- [ ] Calendar blocked for Day 2
- [ ] Workspace organized

**Mental ✅**
- [ ] Understand: 90% will ignore/reject (normal!)
- [ ] Target: 5 replies from 50 DMs (10% is success)
- [ ] Goal: 1-2 demos by end of week
- [ ] Mindset: This is a sprint, not a marathon (30 days)

---

## TROUBLESHOOTING

### Issue: CRM Taking Too Long to Set Up

**Solution:**
- Use Google Sheets as temporary CRM (simple table)
- Columns: Name, Company, LinkedIn, Stage, Date Contacted, Notes
- Migrate to proper CRM in Week 2

### Issue: Don't Have Stripe/Payment Processor

**Solution:**
- Use manual invoicing (Google Docs/Word)
- Bank transfer only (IBAN in invoice)
- Downside: Slower payment, more manual

### Issue: Can't Find 100 Prospects

**Solution:**
- Start with 50 (still sufficient for Week 1)
- Add 10 new prospects daily as you learn
- Quality > quantity (better to have 50 good leads than 100 weak)

### Issue: Demo Rehearsal Over 7 Minutes

**Solution:**
- Cut introduction to 20 seconds (not 30)
- Skip news section if time tight (focus on justice.cz + report)
- Practice 5x more - speed comes with repetition

### Issue: Feeling Overwhelmed

**Solution:**
- Focus on essentials only: CRM + Email + Demo
- Skip nice-to-haves: Dashboards, fancy automation
- Remember: REDACTED report took 5 hours total - you've got this!

---

## DAY 1 COMPLETION CRITERIA

**You're DONE when:**
- ✅ CRM has 50+ leads loaded
- ✅ Stripe/payment method works
- ✅ Calendly/scheduling works
- ✅ Email templates saved
- ✅ 1 demo target fully researched
- ✅ Demo rehearsed (under 7 min)
- ✅ Tomorrow's 50 prospects queued

**If you hit these, you're ready for Day 2 outreach! 🚀**

---

## REWARD YOURSELF 🎉

**Day 1 is setup - boring but critical.**

**Tomorrow (Day 2) is where the fun starts:**
- First LinkedIn DMs sent
- First replies received
- First demos scheduled
- First money made

**Get good sleep tonight. Tomorrow, we grind. 💪**

---

**Document Version:** 1.0
**Est. Completion Time:** 8 hours
**Difficulty:** Medium (lots of tools, but straightforward)
**Next:** Day 2 - Start outreach (see `/docs/roadmap/30-day-implementation-plan.md`)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
