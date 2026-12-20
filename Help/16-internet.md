---
title: "Reach your server from the internet"
symbol: network
order: 16
---

To make a website public, the internet has to be able to find your Mac.

1. Give this Mac a fixed address on your network (in your router's settings, often called a DHCP reservation).
1. In your router, forward an outside port (such as **80**) to that address and the website's port (such as **8080**).
1. Point your domain name at your internet connection's public address (with your domain provider, or a dynamic DNS service if the address changes).

## Tips

- MacServ Mini's HTTPS uses its own certificate authority, which other people's browsers don't trust, so a website open to the internet still carries plain HTTP for most visitors. Don't put anything private on it, and use a password only on your own network.
- Some internet providers block port 80 or don't give you a public address. Their support pages say so.
- Only open the ports you need.
