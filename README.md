# pi5-proxmox-portal

A 2-node **ARM64 Proxmox VE Homelab Cluster** built on **Raspberry Pi 5** and **MikroTik RouterOS**, designed with fault-isolated workloads: one node dedicated to local LLM inference (**Ollama + Qwen3**) and the other hosting a containerized **DevOps & Network Monitoring stack** behind a **Caddy** reverse proxy and internal `.home.arpa` DNS.

---

## Architecture

```mermaid
flowchart LR
    PC["Client PC (VLAN 20)<br/>172.31.0.200"] -->|"Inter-VLAN Routing & DNS<br/>(172.31.0.1)"| MT["MikroTik Router<br/>bridge1: 192.168.0.1<br/>Static DNS: *.home.arpa -> .102"]

    subgraph Cluster["Proxmox VE Cluster: pi-cluster (192.168.0.0/24)"]
        subgraph PVE1["PVE-1 (192.168.0.11) - Pi 5 ARM64"]
            CT102["LXC 102: monitor (192.168.0.102)<br/>2 vCPU | 1024 MiB RAM | 8 GB Disk<br/>Docker: Caddy, Homepage, Beszel, Uptime Kuma"]
        end

        subgraph PVE2["PVE-2 (192.168.0.12) - Pi 5 ARM64"]
            CT101["LXC 101: ai-Qwen3 (192.168.0.101)<br/>4 vCPU | 2400 MiB RAM | 12 GB Disk<br/>Ollama + Qwen3 (0.6B / 1.7B)"]
        end
    end

    MT --> CT102
    CT102 -->|"Reverse Proxy (HTTPS :8006)"| PVE1
    CT102 -->|"Reverse Proxy (HTTPS :8006)"| PVE2
    CT102 -->|"Beszel Agent (:45876)"| PVE1
    CT102 -->|"Beszel Agent (:45876)"| PVE2
```

---

## System Inventory

| Component | Host / IP | Spec / Allocation | Software Stack |
| :--- | :--- | :--- | :--- |
| **Router** | `192.168.0.1` / `172.31.0.1` | MikroTik (RouterOS v7) | `vlan10`, `vlan20`, `bridge1`, Inter-VLAN Routing, Static DNS |
| **Node 1 (`PVE-1`)** | `192.168.0.11` | Pi 5 B (`arm64`), 4 GiB RAM, 29 GB SD | Debian 13 (Trixie), Proxmox VE, `ifupdown2` (`vmbr0`), `beszel-agent` |
| **Node 2 (`PVE-2`)** | `192.168.0.12` | Pi 5 B (`arm64`) | Proxmox VE, `beszel-agent` |
| **LXC `101` (`ai-Qwen3`)** | `192.168.0.101` (on `PVE-2`) | 4 vCPU, 2400 MiB RAM, 12 GB Disk | Debian 13 LXC, Ollama + Qwen3 (`0.6b` / `1.7b`) |
| **LXC `102` (`monitor`)** | `192.168.0.102` (on `PVE-1`) | 2 vCPU, 1024 MiB RAM, 8 GB Disk | Debian 13 LXC, Docker (`caddy`, `homepage`, `beszel`, `uptime-kuma`) |

---

## Service Endpoints

| Domain | Upstream Target | Protocol | Purpose |
| :--- | :--- | :--- | :--- |
| `http://home.home.arpa` | `homepage:3000` | HTTP (`:80`) | Central Homelab Portal |
| `http://beszel.home.arpa` | `beszel:8090` | HTTP (`:80`) | Host Metrics (CPU, RAM, Disk, Temp) |
| `http://status.home.arpa` | `uptime-kuma:3001` | HTTP (`:80`) | Network & Service Availability |
| `https://pve1.home.arpa` | `https://192.168.0.11:8006` | HTTPS (`:443`, `tls internal`) | Proxmox Web UI (Node 1) |
| `https://pve2.home.arpa` | `https://192.168.0.12:8006` | HTTPS (`:443`, `tls internal`) | Proxmox Web UI (Node 2) |

---

## Repository Structure

```text
pi5-proxmox-portal/
├── README.md
├── .gitignore
├── monitor-stack/
│   ├── compose.yaml
│   ├── Caddyfile
│   └── homepage_config/
│       ├── settings.yaml
│       └── services.yaml
├── network/
│   └── mikrotik-dns.rsc
└── docs/
    ├── ai-lxc-setup.md
    └── screenshots/
        ├── homepage-portal.png
        ├── proxmox-cluster.png
        ├── beszel-dashboard.png
        └── uptime-kuma.png
```

---

## Screenshots

### Homelab Portal (`http://home.home.arpa`)
![Homepage Portal](docs/screenshots/homepage-portal.png)

### Proxmox Cluster (`https://pve1.home.arpa`)
![Proxmox Cluster](docs/screenshots/proxmox-cluster.png)

### Host Metrics & Temperature (`http://beszel.home.arpa`)
![Beszel Dashboard](docs/screenshots/beszel-dashboard.png)

### Network & Service Availability (`http://status.home.arpa`)
![Uptime Kuma](docs/screenshots/uptime-kuma.png)

---

## Key Engineering Decisions & Troubleshooting

1. **Unprivileged LXC over KVM VM on 4 GiB RAM:**
   Running KVM VMs on a 4 GiB Pi 5 wastes ~500–800 MiB on guest kernel/QEMU overhead. Using unprivileged LXC containers shares the host kernel and preserves ~2.4 GiB RAM for `qwen3:0.6b` / `qwen3:1.7b` inference, avoiding `zram` swap thrashing.
2. **Workload & Monitoring Fault Isolation:**
   CPU-bound AI inference (`LXC 101`) is isolated on `PVE-2`, while the monitoring stack (`LXC 102`) runs on `PVE-1` so alerts and metrics remain available if the compute node saturates.
3. **Cluster Quorum Hygiene:**
   Removed a decommissioned 3rd node (`PVE-3`) via `pvecm delnode PVE-3` and cleaned stale `/etc/pve/nodes/PVE-3` configs so Corosync `Expected votes` and `Quorum` accurately reflect the 2-node cluster.
4. **Resolving Proxmox `401 Unauthorized` Behind Reverse Proxy:**
   Proxmox sets `PVEAuthCookie` with the `Secure` attribute, causing browsers to drop the cookie over plain `http://`. Enabled HTTPS (`:443`) with Caddy's `tls internal` for `pve1.home.arpa` and `pve2.home.arpa`.
5. **RFC 8375 Internal DNS & Firewall-Aware Health Checks:**
   Used `.home.arpa` instead of `.local` to avoid mDNS (Avahi/Bonjour) collisions, routed DNS across VLANs (`vlan20` -> `bridge1`) on MikroTik, and monitored the MikroTik gateway via TCP port checks where ICMP is dropped by firewall policy.

---

## Known Limitations & Future Roadmap

* **2-Node Quorum:** No QDevice tie-breaker is configured yet; if one node goes down, the remaining node loses quorum until `pvecm expected 1` is set manually or a QDevice is added.
* **SD Card Storage:** Both nodes currently use `local` directory storage on SD cards without shared storage (NFS/Ceph) or NVMe, limiting live migration and long-term write endurance.
* **Internal TLS Trust:** `pve1`/`pve2` use Caddy's internal self-signed CA; installing Caddy's root CA on client devices would eliminate browser warnings.
* **Next Steps:** Add a QDevice on a 3rd lightweight host/router, expose Ollama (`OLLAMA_HOST=0.0.0.0`) with Open WebUI on `ai.home.arpa`, and add automated Proxmox Backup Server / snapshot jobs.
