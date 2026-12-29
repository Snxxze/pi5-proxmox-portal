# Local AI LXC Setup (Ollama + Qwen3 on Raspberry Pi 5)

## 1. Download ARM64 LXC Template
```bash
sudo pveam update
sudo pveam download local debian-13-standard_13.6-1_arm64.tar.zst
```

## 2. Create Unprivileged LXC (`101`)
* **CTID:** `101` (`ai-Qwen3`)
* **CPU:** `4` cores
* **Memory:** `2400` MiB (keeps `qwen3:1.7b` from heavy swap thrashing on 4 GiB host)
* **Swap:** `512` MiB
* **Disk:** `12` GiB (`local`)
* **Network:** `vmbr0`, Static `192.168.0.101/24`, Gateway `192.168.0.1`, DNS `8.8.8.8`
* **Features:** `nesting=1`

## 3. Install Ollama Inside LXC `101`
```bash
apt update && apt upgrade -y
apt install -y curl ca-certificates zstd
curl -fsSL https://ollama.com/install.sh | sh
```

## 4. Run Qwen3 Models
* `ollama run qwen3:0.6b` (~523 MB download — fastest, lowest RAM footprint)
* `ollama run qwen3:1.7b` (~1.4 GB download — higher reasoning quality, fits within 2400 MiB LXC)
