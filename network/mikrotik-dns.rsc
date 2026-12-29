# MikroTik RouterOS v7 - Internal Static DNS (RFC 8375 .home.arpa)
# Ensure "Allow Remote Requests" is enabled under /ip/dns

/ip dns set allow-remote-requests=yes

/ip dns static add name=home.home.arpa address=192.168.0.102
/ip dns static add name=beszel.home.arpa address=192.168.0.102
/ip dns static add name=status.home.arpa address=192.168.0.102
/ip dns static add name=pve1.home.arpa address=192.168.0.102
/ip dns static add name=pve2.home.arpa address=192.168.0.102
