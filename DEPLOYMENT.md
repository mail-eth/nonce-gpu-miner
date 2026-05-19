# NONCE GPU Miner - Deployment Guide

## Quick Deploy to RTX 3080 Server

### Server Info
```
Host: 46.110.60.136
Port: 40000
User: 5d236e0a-f450-427e-90a7-9832a8eac481
```

## Step-by-Step Deployment

### 1. Package the Miner (Local Machine)

```bash
cd /Users/ilham
tar -czf nonce-gpu-miner.tar.gz nonce-miner-gpu/
```

### 2. Upload to Server

```bash
scp -P 40000 nonce-gpu-miner.tar.gz 5d236e0a-f450-427e-90a7-9832a8eac481@46.110.60.136:~
```

### 3. Connect to Server

```bash
ssh -p 40000 5d236e0a-f450-427e-90a7-9832a8eac481@46.110.60.136
```

### 4. Extract and Setup

```bash
# Extract package
tar -xzf nonce-gpu-miner.tar.gz
cd nonce-miner-gpu

# Run deployment script
chmod +x deploy.sh
sudo ./deploy.sh
```

### 5. Configure Private Key

```bash
nano .env
```

Change this line:
```
PRIVATE_KEY=your_private_key_here
```

To your actual private key (without 0x prefix).

### 6. Start Mining!

```bash
./mine.sh
```

## Alternative: Manual Commands

If you prefer to run commands manually:

```bash
# Connect to server
ssh -p 40000 5d236e0a-f450-427e-90a7-9832a8eac481@46.110.60.136

# Create directory
mkdir -p ~/nonce-miner-gpu
cd ~/nonce-miner-gpu

# You'll need to upload files here
# Then run:
sudo apt-get update
sudo apt-get install -y python3 python3-pip cuda-toolkit-12-2
pip3 install web3 pycuda numpy eth-account hexbytes

# Create .env
nano .env
# Add your config

# Start mining
python3 nonce_gpu_miner.py
```

## Monitoring

### Check GPU Usage

```bash
watch -n 1 nvidia-smi
```

### Check Mining Logs

```bash
# Mining runs in foreground, you'll see output directly
# To run in background:
nohup ./mine.sh > mining.log 2>&1 &

# View logs:
tail -f mining.log
```

### Check Process

```bash
ps aux | grep nonce
```

## Troubleshooting

### CUDA Not Found

```bash
export PATH=/usr/local/cuda/bin:$PATH
export LD_LIBRARY_PATH=/usr/local/cuda/lib64:$LD_LIBRARY_PATH
```

### Permission Denied

```bash
chmod +x mine.sh deploy.sh setup.sh
```

### Python Module Not Found

```bash
pip3 install --upgrade web3 pycuda numpy eth-account hexbytes
```

## Performance Tuning for RTX 3080

Your server specs:
- RTX 3080 (10GB VRAM)
- 36 TFLOPS
- CUDA 12.2

Optimal settings:
```bash
./mine.sh --threads 256 --batch-size 10000000
```

For maximum performance:
```bash
./mine.sh --threads 512 --batch-size 20000000
```

## Security Checklist

- [ ] Using dedicated wallet
- [ ] Private key in .env (not committed to git)
- [ ] Minimal ETH in wallet (just for gas)
- [ ] Verified contract address
- [ ] Monitoring wallet activity

## Expected Performance

- **Hashrate**: 80-120 MH/s
- **Time per solution**: 1-10 seconds (depends on difficulty)
- **Gas per mine**: ~0.0001-0.001 ETH

## Stopping the Miner

```bash
# If running in foreground:
Ctrl+C

# If running in background:
pkill -f nonce_gpu_miner
```

## Useful Commands

```bash
# Check GPU temperature
nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader

# Check GPU utilization
nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader

# Monitor continuously
watch -n 1 nvidia-smi

# Check ETH balance
# (add to your local machine, not server)
cast balance YOUR_ADDRESS --rpc-url https://base.drpc.org
```
