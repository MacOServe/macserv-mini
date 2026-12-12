---
title: "When something goes wrong"
symbol: stethoscope
order: 18
---

Start with the alerts on Overview: they say what's wrong and often how to fix it.

1. Look at Web's **Logs** tab. The last lines usually explain an error.
1. **Activity** lists everything MacServe Mini has done, including failures.
1. If a website says its port is in use, another program is already using it. Stop that program, or choose another port for the website.
1. If a website says MacServe Mini can't open its folder, remove the website and add the folder again.
1. If other devices can't reach a website, check that the website is on and that the Mac's firewall (in **System Settings › Network**) allows MacServe Mini to accept connections.
