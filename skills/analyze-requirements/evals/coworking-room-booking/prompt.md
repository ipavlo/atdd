---
tags: [skill-creator]
max_turns: 40
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit, Bash]
---

we're adding room booking to our coworking app (repo is empty so far, we'll write the code later). before anyone writes code I want this analyzed properly so we can do acceptance tests first. here's literally everything the PO wrote in the ticket:

"Members should be able to book meeting rooms by the hour. Rooms have different capacity. No double bookings obviously. Basic plan members get 5 booking hours per month, Pro members unlimited. If you cancel less than 2h before the start you get charged. Admins can block a room for maintenance."

save the analysis in the repo pls
