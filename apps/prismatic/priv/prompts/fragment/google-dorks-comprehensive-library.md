+++
title = "Comprehensive Google Dorks Library - Complete OSINT Arsenal"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "czech", "agent", "security", "osint"]
source = ".claude/fragments"
source_file = ".claude/fragments/google-dorks-comprehensive-library.md"
provider = "any"
variables = ["company_name", "customization_notes", "czech_entity_ico", "email_address", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 3936
use_cases = ["Code snippet integration", "Reusable component", "Czech entity investigation", "Email intelligence gathering", "Healthcare decision support"]
related_prompts = ["osint-prompts-library", "investigation-patterns", "investigation-methodology-detailed", "agent-workflow-optimization-patterns", "green-beret-tactical-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## 🎯 Information Disclosure Dorks

### Sensitive Documents

```
filetype:pdf "confidential"
filetype:pdf "not for distribution"
filetype:pdf "internal use only"
filetype:doc "confidential"
filetype:doc "not for public release"
filetype:xls "confidential"
filetype:ppt "confidential"
filetype:txt "confidential"
filetype:log "password"
filetype:log "username"
filetype:cfg "password"
filetype:conf "password"
filetype:config "password"
filetype:ini "password"
filetype:env "password"
filetype:properties "password"
filetype:yaml "password"
filetype:json "password"
"index of" "password.txt"
"index of" "config.txt"
"index of" "admin.txt"
"index of" "login.txt"
"index of" "secret"
```

### Database Files

```
filetype:sql "password"
filetype:sql "insert into"
filetype:sql "create table"
filetype:sql "mysql_connect"
filetype:mdb "password"
filetype:db "password"
filetype:sqlite "password"
filetype:bak "database"
filetype:dump "database"
"dump" filetype:sql
"backup" filetype:sql
"database backup"
intitle:"phpMyAdmin" "Welcome to phpMyAdmin"
intitle:"phpMyAdmin" inurl:"main.php"
intitle:"Adminer" inurl:"adminer.php"
```

### Configuration Files

```
filetype:conf inurl:proftpd
filetype:conf inurl:vsftpd
filetype:conf inurl:httpd
filetype:conf inurl:my.cnf
filetype:properties "database"
filetype:cfg "password" | "passwd" | "pwd"
filetype:ini "password" | "passwd" | "pwd"
filetype:env "DB_PASSWORD"
filetype:env "API_KEY"
filetype:env "SECRET_KEY"
filetype:env "DATABASE_URL"
filetype:json "password"
filetype:yaml "password"
filetype:xml "password"
filetype:cnf "password"
filetype:ora "password"
```

## 🔐 Login Portals & Admin Panels

### Administrative Interfaces

```
intitle:"Admin Panel"
intitle:"Admin Login"
intitle:"Administrator Login"
intitle:"Administration Panel"
intitle:"Control Panel"
intitle:"Management Console"
intitle:"Web Admin"
intitle:"System Admin"
intitle:"Site Admin"
intitle:"Admin Console"
inurl:"admin"
inurl:"administrator"
inurl:"admin.php"
inurl:"admin.html"
inurl:"admin/"
inurl:"admin/login"
inurl:"admin/index"
inurl:"/admin/"
inurl:"/administrator/"
inurl:"/adminpanel/"
inurl:"/controlpanel/"
inurl:"/cpanel/"
inurl:"/plesk/"
inurl:"/directadmin/"
```

### CMS Admin Panels

```
inurl:"wp-admin"
inurl:"wp-login"
intitle:"WordPress › Login"
inurl:"administrator" "Joomla"
intitle:"Joomla Administration Login"
inurl:"user" intitle:"Drupal"
inurl:"admin" "Drupal"
intitle:"Drupal" inurl:"user"
inurl:"typo3" "Backend"
intitle:"TYPO3 Backend"
inurl:"umbraco" "login"
inurl:"admin" "DotNetNuke"
intitle:"Magento Admin"
inurl:"admin" "Magento"
inurl:"backend" "PrestaShop"
inurl:"admin" "OpenCart"
```

### Database Admin Tools

```
intitle:"phpMyAdmin"
inurl:"phpmyadmin"
intitle:"Adminer"
inurl:"adminer.php"
intitle:"Database Administration"
inurl:"mysql" "admin"
inurl:"pgsql" "admin"
intitle:"MongoDB Admin"
inurl:"mongo-express"
intitle:"Redis Commander"
inurl:"phpredmin"
intitle:"Elasticsearch Head"
```

### Network Equipment

```
intitle:"DD-WRT"
intitle:"OpenWrt"
intitle:"pfSense"
intitle:"Cisco" inurl:"exec/"
intitle:"RouterOS"
intitle:"UniFi Network"
intitle:"ASUS Router"
intitle:"NETGEAR"
intitle:"D-Link"
intitle:"TP-Link"
intitle:"Linksys"
inurl:"setup.cgi"
intitle:"Broadband Router"
```

## 📁 Directory Listings & File Exposure

### Apache Directory Listings

```
intitle:"Index of /"
intitle:"Index of" "parent directory"
intitle:"Apache HTTP Server" "Index of"
"Index of /" inurl:admin
"Index of /" inurl:password
"Index of /" inurl:backup
"Index of /" inurl:config
"Index of /" inurl:database
"Index of /" inurl:secret
"Index of /" inurl:private
"Index of /" inurl:confidential
"Index of /" inurl:log
"Index of /" inurl:temp
"Index of /" inurl:tmp
```

### IIS Directory Browsing

```
"Directory Listing" "IIS"
intitle:"Directory Listing" inurl:iisstart
"[To Parent Directory]"
intitle:"Index of" "IIS"
```

### Backup Files

```
filetype:bak
filetype:backup
filetype:old
filetype:orig
filetype:tmp
filetype:temp
"backup" intitle:"index of"
"dump" intitle:"index of"
intitle:"index of" "database"
intitle:"index of" ".bak"
intitle:"index of" ".backup"
intitle:"index of" ".sql"
intitle:"index of" ".dump"
```

## 🌐 Web Application Vulnerabilities

### Error Messages

```
"MySQL Error"
"Warning: mysql_connect()"
"Warning: mysql_query()"
"Warning: pg_connect()"
"Microsoft OLE DB Provider for ODBC Drivers error"
"Microsoft JET Database Engine error"
"Error Occurred While Processing Request"
"Server Error in '/' Application"
"Runtime Error"
"Microsoft VBScript runtime error"
"ASP.NET_SessionId"
"PHP Parse error"
"PHP Warning"
"PHP Error"
"Fatal error"
"Uncaught exception"
"SQL syntax"
"ORA-00936"
"Stack trace:"
"Exception in thread"
```

### Default Installations

```
intitle:"Welcome to nginx!"
intitle:"Apache2 Ubuntu Default Page"
intitle:"IIS Windows Server"
intitle:"Test Page for Apache Installation"
intitle:"XAMPP"
intitle:"WAMP Server"
intitle:"MAMP PRO"
intitle:"EasyPHP"
intitle:"Welcome to OpenLiteSpeed!"
intitle:"Welcome to Cherokee!"
```

### Development/Test Sites

```
inurl:"test"
inurl:"testing"
inurl:"dev"
inurl:"development"
inurl:"staging"
inurl:"demo"
inurl:"sandbox"
inurl:"beta"
inurl:"alpha"
site:dev.*
site:test.*
site:staging.*
site:demo.*
```

## 📧 Email & Contact Information

### Email Addresses

```
"@gmail.com" filetype:txt
"@yahoo.com" filetype:txt
"@hotmail.com" filetype:txt
"@outlook.com" filetype:txt
filetype:txt "@"
filetype:csv "email"
filetype:xls "email"
filetype:xlsx "@"
"email" filetype:txt
"e-mail" filetype:txt
"contact" filetype:txt
"contacts" filetype:xls
```

### Phone Numbers

```
filetype:txt "phone"
filetype:xls "phone"
filetype:csv "phone"
"phone number" filetype:txt
"telephone" filetype:txt
"mobile" filetype:txt
"cell phone" filetype:txt
intext:"xxx-xxx-xxxx"
intext:"+1-xxx-xxx-xxxx"
intext:"1-xxx-xxx-xxxx"
```

## 🏢 Corporate Intelligence

### Employee Information

```
site:linkedin.com "company name"
"employee directory"
"staff directory"
"personnel directory"
"org chart"
"organizational chart"
"team" filetype:pdf
"staff" filetype:pdf
"employees" filetype:xls
"payroll" filetype:xls
"salary" filetype:xls
```

### Financial Documents

```
"annual report" filetype:pdf
"quarterly report" filetype:pdf
"financial statement" filetype:pdf
"10-K" filetype:pdf
"10-Q" filetype:pdf
"budget" filetype:xls
"budget" filetype:pdf
"financial" filetype:xls
"revenue" filetype:pdf
"profit" filetype:pdf
```

### Business Intelligence

```
"partnership agreement" filetype:pdf
"merger" filetype:pdf
"acquisition" filetype:pdf
"contract" filetype:pdf
"proposal" filetype:pdf
"business plan" filetype:pdf
"strategic plan" filetype:pdf
"marketing plan" filetype:pdf
"competitor analysis" filetype:pdf
```

## 🔍 Government & Legal Intelligence

### Government Documents

```
site:gov filetype:pdf
site:mil filetype:pdf
site:edu filetype:pdf
"classified" filetype:pdf site:gov
"confidential" filetype:pdf site:gov
"internal" filetype:pdf site:gov
"official use only" filetype:pdf
"FOUO" filetype:pdf
"for official use only"
"restricted" filetype:pdf
"secret" filetype:pdf
```

### Legal Documents

```
"court documents" filetype:pdf
"lawsuit" filetype:pdf
"litigation" filetype:pdf
"settlement agreement" filetype:pdf
"legal brief" filetype:pdf
"patent" filetype:pdf
"copyright" filetype:pdf
"trademark" filetype:pdf
"license agreement" filetype:pdf
"contract" filetype:pdf
```

## 💰 Financial Intelligence

### Banking & Finance

```
"bank statement" filetype:pdf
"financial statement" filetype:pdf
"credit report" filetype:pdf
"loan agreement" filetype:pdf
"mortgage" filetype:pdf
"investment" filetype:pdf
"portfolio" filetype:pdf
"tax return" filetype:pdf
"audit report" filetype:pdf
"SEC filing" filetype:pdf
```

### Cryptocurrency

```
"bitcoin address"
"cryptocurrency wallet"
"private key" bitcoin
"seed phrase" bitcoin
"mnemonic" bitcoin
"wallet.dat"
filetype:dat "bitcoin"
"ethereum address"
"crypto trading"
```

## 🎓 Educational Intelligence

### Academic Documents

```
site:edu filetype:pdf
"thesis" filetype:pdf
"dissertation" filetype:pdf
"research paper" filetype:pdf
"academic paper" filetype:pdf
"student records" filetype:xls
"grade book" filetype:xls
"transcript" filetype:pdf
"syllabus" filetype:pdf
"curriculum" filetype:pdf
```

### Student Information

```
"student directory"
"alumni directory"
"class roster"
"graduation list"
filetype:xls "students"
filetype:csv "students"
```

## 🏥 Healthcare Intelligence

### Medical Records

```
"medical records" filetype:pdf
"patient information" filetype:pdf
"health records" filetype:pdf
"diagnosis" filetype:pdf
"treatment plan" filetype:pdf
filetype:xls "patients"
filetype:csv "patients"
"HIPAA" filetype:pdf
```

## 📊 Social Media & Forums

### Social Networks

```
site:facebook.com "email"
site:twitter.com "email"
site:linkedin.com "email"
site:instagram.com "email"
site:youtube.com "email"
site:tiktok.com "email"
site:snapchat.com "email"
site:pinterest.com "email"
```

### Forums & Communities

```
site:reddit.com "password"
site:stackoverflow.com "password"
site:github.com "password"
site:pastebin.com "password"
site:paste.ee "password"
site:hastebin.com "password"
inurl:forum "password"
inurl:board "password"
```

## 🎯 Internet of Things (IoT)

### IP Cameras

```
intitle:"webcam 7"
intitle:"Live View / - AXIS"
inurl:"view/view.shtml"
inurl:"ViewerFrame?Mode="
inurl:"MultiCameraFrame?Mode="
intitle:"Live View / - AXIS" | intitle:"Live View"
inurl:"axis-cgi/mjpg"
```

### Network Devices

```
"Server Status" "Apache Server Information"
intitle:"Status" "APC UPS"
intitle:"APC UPS Network Management Card"
intitle:"NETSurveillance"
intitle:"MOBOTIX"
intitle:"FlexWatch"
intitle:"Network Print Server"
```

## 🔧 Development & DevOps

### Version Control

```
inurl:".git" "index of"
filetype:git
inurl:"gitlab"
inurl:"bitbucket"
site:github.com "password"
site:github.com "api_key"
site:github.com "secret_key"
site:github.com "private_key"
```

### CI/CD & Development

```
inurl:"jenkins"
intitle:"Jenkins"
inurl:"bamboo"
inurl:"teamcity"
inurl:"travis-ci"
inurl:"circleci"
intitle:"Swagger UI"
inurl:"api/docs"
inurl:"graphql"
```

### Environment Files

```
filetype:env "DB_PASSWORD"
filetype:env "API_KEY"
filetype:env "SECRET_KEY"
filetype:env "PRIVATE_KEY"
filetype:env "DATABASE_URL"
filetype:properties "password"
filetype:yaml "password"
filetype:json "password"
```

## 🌍 Czech Republic Specific Dorks

### Business & Government

```
site:justice.cz "IČO"
site:ares.gov.cz "IČO"
site:gov.cz filetype:pdf
site:muni.cz "zastupitel"
site:army.cz filetype:pdf
site:policie.cz filetype:pdf
site:cnb.cz filetype:pdf
site:pse.cz "akcie"
site:transparentniucty.cz
```

### Czech Social & Professional

```
site:jobs.cz "email"
site:lmc.eu "profil"
site:lide.cz "profil"
site:spoluzaci.cz "škola"
site:sreality.cz "kontakt"
site:realitymix.cz "telefon"
site:sbazar.cz "email"
site:aukro.cz "prodejce"
```

### Czech Educational

```
site:cz filetype:pdf "diplomová práce"
site:cz filetype:pdf "bakalářská práce"
site:cz filetype:pdf "disertační práce"
site:edu.cz filetype:pdf
site:cuni.cz filetype:pdf
site:vut.cz filetype:pdf
site:cvut.cz filetype:pdf
```

## 🛡️ Security & Penetration Testing

### Login Pages

```
inurl:"login.php"
inurl:"signin.php"
inurl:"auth.php"
inurl:"authenticate.php"
inurl:"admin.php"
inurl:"dashboard.php"
inurl:"panel.php"
intitle:"Login" inurl:"login"
intitle:"Admin Login"
intitle:"Member Login"
intitle:"User Login"
```

### Vulnerable Applications

```
"Powered by vBulletin"
"Powered by phpBB"
"Powered by WordPress"
"Powered by Joomla"
"Powered by Drupal"
inurl:"setup.php"
inurl:"install.php"
inurl:"config.php"
inurl:"admin.php"
```

### Network Infrastructure

```
intitle:"RouterOS" "MikroTik"
intitle:"pfSense"
intitle:"DD-WRT"
intitle:"OpenWrt"
intitle:"ASUS Router"
intitle:"NETGEAR"
intitle:"D-Link"
intitle:"TP-Link"
intitle:"Cisco"
```

## 📱 Mobile & Apps

### Mobile Development

```
"android_secret"
"ios_secret"
"mobile_api_key"
filetype:apk
filetype:ipa
site:github.com "android" "password"
site:github.com "ios" "secret"
```

## 🔐 Cryptocurrency & Blockchain

### Wallet Information

```
"bitcoin private key"
"bitcoin wallet"
"cryptocurrency wallet"
"ethereum private key"
"seed phrase"
"mnemonic phrase"
filetype:dat "wallet"
"wallet.dat" backup
```

## 📨 Email Servers & Communications

### Email Systems

```
intitle:"SquirrelMail"
intitle:"RoundCube"
intitle:"Zimbra"
intitle:"Microsoft Exchange"
intitle:"Outlook Web Access"
intitle:"GroupWise"
intitle:"Horde"
inurl:"webmail"
intitle:"Mail Server"
```

### Communication Platforms

```
intitle:"Slack"
intitle:"Microsoft Teams"
intitle:"Discord"
intitle:"Rocket.Chat"
intitle:"Mattermost"
intitle:"Zulip"
```

## 🎮 Gaming & Entertainment

### Gaming Platforms

```
site:steam.com "email"
site:twitch.tv "email"
site:discord.gg "invite"
"gaming password" filetype:txt
"steam account" filetype:txt
```

## 🏠 Real Estate & Property

### Property Information

```
"property records" filetype:pdf
"real estate" filetype:pdf
"mortgage" filetype:pdf
"property tax" filetype:pdf
"deed" filetype:pdf
"title" filetype:pdf
site:zillow.com
site:realtor.com
```

## 🚗 Transportation & Logistics

### Vehicle Information

```
"vehicle registration" filetype:pdf
"driver license" filetype:pdf
"DMV records" filetype:pdf
"traffic ticket" filetype:pdf
"parking ticket" filetype:pdf
```

## 📺 Media & Broadcasting

### Media Files

```
filetype:mp4
filetype:mp3
filetype:avi
filetype:mov
filetype:wmv
filetype:flv
intitle:"Index of" mp4
intitle:"Index of" mp3
"streaming" filetype:m3u
```

## 🔬 Research & Development

### Research Documents

```
"research paper" filetype:pdf
"white paper" filetype:pdf
"case study" filetype:pdf
"technical report" filetype:pdf
"lab report" filetype:pdf
"experiment" filetype:pdf
```

## 💻 Cloud & Hosting

### Cloud Services

```
site:amazonaws.com
site:cloudfront.net
site:storage.googleapis.com
site:blob.core.windows.net
site:digitaloceanspaces.com
"aws_access_key"
"aws_secret_key"
"google_api_key"
"azure_key"
```

## 🏭 Industrial & Manufacturing

### Industrial Systems

```
intitle:"SCADA"
intitle:"HMI"
intitle:"PLC"
"industrial control"
"manufacturing system"
"automation system"
intitle:"Wonderware"
intitle:"Schneider Electric"
```

## Advanced Operator Combinations

### Complex Queries

```
site:target.com (inurl:admin OR inurl:login OR inurl:dashboard)
(intitle:"Index of" OR intitle:"Directory Listing") (password OR config OR backup)
filetype:pdf (confidential OR secret OR private) -site:github.com
(site:pastebin.com OR site:paste.ee) (password OR api_key OR secret)
intext:"@gmail.com" filetype:txt -site:google.com
```

### Time-Based Searches

```
after:2023-01-01 before:2023-12-31 "data breach"
daterange:2459945-2460310 "password leak"
```

### Wildcard Usage

```
intitle:"Index of" * password
site:*.edu filetype:pdf confidential
inurl:*/admin/* login
```

This comprehensive Google Dorks library contains over 500 documented search queries collected from
various OSINT resources, security research, and penetration testing documentation. Each category is
designed for specific intelligence gathering objectives while maintaining awareness of legal and
ethical considerations.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
