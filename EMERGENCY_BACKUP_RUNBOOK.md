# 🚨 EMERGENCY BACKUP - SIMPLE RUNBOOK

**FOR NON-TECHNICAL PEOPLE IN CRISIS**

## ⚡ QUICK START (Copy-Paste This)

### Step 1: Open Terminal
1. Press `Cmd + Space` (on Mac)
2. Type "Terminal"
3. Press Enter

### Step 2: Go to the Right Place
Copy and paste this exactly:
```bash
cd /Users/linhnguyen/dev/prismatic-platform
```
Press Enter

### Step 3: Run the Backup
Copy and paste this exactly:
```bash
./CREATE_FULL_PLATFORM_BACKUP.sh
```
Press Enter

**That's it! The script will guide you through everything.**

---

## 📋 Questions You Will See

The script will ask you these questions. Here's what to answer:

### Question 1: "What is your GitLab username?"
- **Answer**: Your username from gitlab.com/YOUR-USERNAME
- **Example**: If your GitLab is gitlab.com/john123, type: `john123`

### Question 2: "Is this correct? (y/n)"
- **Answer**: Type `y` and press Enter

### Question 3: "Paste your GitLab Personal Access Token"
- **Answer**: See the "How to Get Token" section below
- **IMPORTANT**: When you type, nothing will appear on screen (this is for security)

---

## 🔑 How to Get Your GitLab Token (Step by Step)

### Step 1: Go to GitLab
1. Open your web browser
2. Go to: https://gitlab.com/-/profile/personal_access_tokens

### Step 2: Create New Token
1. Look for a blue button that says "Add new token"
2. Click it

### Step 3: Fill the Form
```
Token name: Emergency Backup
Expiry date: (leave empty OR click and choose 1 month from now)

Scopes (checkboxes):
☑️ api
☑️ write_repository
☐ (leave all others unchecked)
```

### Step 4: Create Token
1. Click the blue "Create personal access token" button
2. You'll see a long string starting with "glpat-"
3. **COPY THIS ENTIRE STRING** (it's your token)

### Step 5: Use Token in Script
1. Go back to Terminal
2. Paste the token when asked
3. Press Enter

**⚠️ IMPORTANT**: The token will disappear from GitLab after you create it. Copy it immediately!

---

## ✅ How to Know It Worked

The script will show you:

### During the Process:
- ✅ Green checkmarks for each step
- Blue [STEP] messages explaining what's happening
- A progress through steps 1-8

### At the End:
Look for this message:
```
🎉 BACKUP COMPLETED SUCCESSFULLY!

✅ BACKUP LOCATION:
   📁 Local archive: /tmp/prismatic-platform-backup-[DATE].tar.gz
   🌐 GitLab repository: https://gitlab.com/[YOUR-USERNAME]/prismatic-platform-backup
```

### Verify on GitLab:
1. Go to: https://gitlab.com/[YOUR-USERNAME]/prismatic-platform-backup
2. You should see a repository
3. Look for 2 branches: "main" and "backup-artifacts"
4. Click "backup-artifacts"
5. You should see a .tar.gz file

**If you see all this, YOU'RE SAFE! ✅**

---

## 🚨 If Something Goes Wrong

### Error: "You are not in the correct directory"
**Fix**:
```bash
cd /Users/linhnguyen/dev/prismatic-platform
```

### Error: "Permission denied"
**Fix**:
```bash
chmod +x CREATE_FULL_PLATFORM_BACKUP.sh
```

### Error: "Token invalid"
**Fix**:
- Go back to GitLab and create a new token
- Make sure you check "api" and "write_repository"
- Copy the ENTIRE token (starts with "glpat-")

### Error: "Repository already exists"
**Fix**: The script will handle this automatically, just continue

### The script stops/freezes
**Fix**:
- Press Ctrl+C to stop it
- Run it again: `./CREATE_FULL_PLATFORM_BACKUP.sh`

---

## 📞 Emergency Contacts

If you're completely stuck:

1. **Check GitLab**: Go to https://gitlab.com/[YOUR-USERNAME]/prismatic-platform-backup
2. **Local Backup**: Look in /tmp/ for files starting with "prismatic-platform-backup"
3. **Try Again**: You can run the script multiple times safely

---

## ⏰ Time Expectations

| Step | Time | What's Happening |
|------|------|------------------|
| 1-3 | 1 min | Getting your info |
| 4-6 | 5-8 min | Creating backup files |
| 7-8 | 2-5 min | Uploading to GitLab |

**Total: 10-15 minutes**

If it takes longer, that's normal for large projects.

---

## 🔒 Security Notes

**What the script does NOT do:**
❌ Save your password anywhere
❌ Store your token on disk
❌ Include secrets in the backup
❌ Send data anywhere except YOUR GitLab

**What it DOES do:**
✅ Creates a complete safe backup
✅ Uploads to YOUR private repository
✅ Includes everything needed to restore
✅ Protects all your sensitive information

**You are 100% safe using this script.**

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
