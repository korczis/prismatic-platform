For strategical one pager from [INDUSTRY] generate hierarchy of job titles [DEPTH] levels deep in [FORMAT] format
Output should be flat list with references using (slug)

Start from highest level top down

- CEO
- C-Level
- Upper Management
- Middle Management
- Lower Management
- Lead Roles
- Senior Roles
- Roles

Each should contain:

- title
- slug
- description
- reporting to (slug)
- depth level

See data snippet below for information about structure and required fields:

```
- title: Chief Executive Officer
  slug: ceo
  description: The top executive responsible for overall strategic direction and performance.
  reporting_to: board_of_directors
  depth: 1
```

Now generate [EMPLOYEES_COUNT] Users and assign them to roles based on quasi-real distribution in real-world company.
Produce output in [FORMAT] format.

Empirically real world numbers are something like this so keep distribution real.

	1.	C-Level Executives (CEO, CTO, COO, CFO): 1-2%
	2.	VPs: 3-5%
	3.	Managers: 10-15%
	4.	Team Leads: 10-15%
	5.	Senior Roles: 15-20%
	6.	Individual Contributors (Engineers, Production Workers): 50-60%

Show short preview in coversation but provide full files meeting all required criteria for download.

Datasctructure representing employee

```
- name: Tomas Korcak
  role: cto
  email: tomas.korcak@alaigned.com
```

INDUSTRY: automotive
DEPTH: 7
EMPLOYEES_COUNT: 100
FORMAT: pretty printed json
