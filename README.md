# NONCE GPU Miner

GPU-accelerated mining for NONCE token on Base network. Optimized for NVIDIA RTX 3080.

## Overview

This is a high-performance GPU miner for NONCE token that uses CUDA to accelerate keccak256 hashing. Achieves **100-1000x faster** mining compared to CPU-based mining.

### Performance

- **CPU Mining**: ~1,000 - 10,000 H/s
- **GPU Mining (RTX 3080)**: ~100,000,000 H/s (100 MH/s)

Expected performance gain: **10,000x - 100,000x faster**

## Features

- ✅ CUDA-accelerated keccak256 hashing
- ✅ Batch processing (millions of nonces in parallel)
- ✅ Real-time hashrate monitoring
- ✅ Automatic difficulty adjustment
- ✅ Profitability estimation
- ✅ Transaction submission and confirmation
- ✅ Continuous mining loop
- ✅ Optimized for RTX 3080 (works on other NVIDIA GPUs)

## Requirements

### Hardware
- NVIDIA GPU with CUDA support (Compute Capability 3.5+)
- Recommended: RTX 3080 or better
- Minimum 4GB VRAM
- 8GB+ RAM

### Software
- Ubuntu 20.04+ or Debian 11+ (Linux required for CUDA)
- NVIDIA Driver 525.60.13+
- CUDA Toolkit 12.x
- Python 3.8+
- Base network wallet with ETH for gas fees

## Installation

### Quick Setup (Automated)

```bash
cd nonce-miner-gpu
chmod +x setup.sh
./setup.sh
```

This will:
1. Check Python and CUDA installation
2. Install system dependencies
3. Install Python packages
4. Create .env configuration file
5. Test GPU setup

### Manual Setup

**1. Install NVIDIA Driver**

```bash
# Check if driver is installed
nvidia-smi

# If not installed, install driver
sudo apt-get update
sudo apt-get install -y nvidia-driver-535
sudo reboot
```

**2. Install CUDA Toolkit 12.x**

```bash
wget https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2204/x86_64/cuda-keyring_1.1-1_all.deb
sudo dpkg -i cuda-keyring_1.1-1_all.deb
sudo apt-get update
sudo apt-get install -y cuda-toolkit-12-2
```

Add to `~/.bashrc`:
```bash
export PATH=/usr/local/cuda-12.2/bin:$PATH
export LD_LIBRARY_PATH=/usr/local/cuda-12.2/lib64:$LD_LIBRARY_PATH
```

**3. Install Python Dependencies**

```bash
pip3 install -r requirements.txt
```

**4. Configure Environment**

```bash
cp .env.example .env
# Edit .env and add your private key
nano .env
```

## Configuration

Edit `.env` file:

```bash
# Your wallet private key (NEVER share this!)
PRIVATE_KEY=your_private_key_here

# Base network RPC URL
BASE_RPC_URL=https://mainnet.base.org

# GPU settings (optional)
CUDA_THREADS_PER_BLOCK=256
CUDA_BATCH_SIZE=10000000
```

### GPU Tuning

**Threads per block**: 128, 256, 512, or 1024
- RTX 3080: Use 256 or 512
- Lower-end GPUs: Use 128 or 256

**Batch size**: Number of nonces per GPU batch
- RTX 3080: 10,000,000 - 50,000,000
- Lower VRAM: 1,000,000 - 5,000,000

## Usage

### Basic Mining

```bash
./mine.sh
```

### Advanced Options

```bash
# Custom RPC endpoint
./mine.sh --rpc https://your-base-rpc.com

# Limited iterations (for testing)
./mine.sh --iterations 5

# Custom GPU settings
./mine.sh --threads 512 --batch-size 20000000

# Test GPU setup
./mine.sh --test
```

### Direct Python Usage

```bash
# Basic mining
python3 nonce_gpu_miner.py

# With options
python3 nonce_gpu_miner.py \
  --private-key 0xYOUR_KEY \
  --rpc https://mainnet.base.org \
  --threads 256 \
  --batch-size 10000000 \
  --iterations 10
```

## How It Works

### Mining Algorithm

1. **Fetch Challenge**: Get current mining challenge from NONCE contract
2. **GPU Mining**: Compute millions of keccak256 hashes in parallel
   ```
   hash = keccak256(challenge || miner_address || nonce)
   if hash < difficulty: solution found
   ```
3. **Submit Solution**: Send winning nonce to contract
4. **Repeat**: Continue mining loop

### GPU Acceleration

The CUDA kernel processes millions of nonces simultaneously:
- Each GPU thread tests one nonce
- RTX 3080 has 8,704 CUDA cores
- Batch size of 10M = ~1,150 batches per GPU pass
- Result: 100+ MH/s vs 10 KH/s on CPU

## Performance Optimization

### For RTX 3080

Optimal settings:
```bash
--threads 256
--batch-size 10000000
```

Expected hashrate: **80-120 MH/s**

### For Other GPUs

**RTX 3090/4090**:
```bash
--threads 512
--batch-size 20000000
```

**RTX 3060/3070**:
```bash
--threads 256
--batch-size 5000000
```

**GTX 1080/1660**:
```bash
--threads 128
--batch-size 2000000
```

## Profitability

Mining is profitable when:
```
NONCE_reward_value > gas_cost
```

The miner displays profitability estimates before each mining attempt.

### Gas Costs

- Typical gas per mine: ~250,000 gas
- Base network gas price: ~0.001-0.01 gwei
- Cost per mine: ~0.0001-0.001 ETH

### Monitoring

- Check NONCE price on Base DEXs
- Monitor Base gas prices
- Track your hashrate
- Calculate: (reward * price) - gas_cost

## Troubleshooting

### CUDA Not Found

```bash
# Check CUDA installation
nvcc --version

# If not found, install CUDA toolkit
sudo apt-get install cuda-toolkit-12-2

# Add to PATH
export PATH=/usr/local/cuda/bin:$PATH
export LD_LIBRARY_PATH=/usr/local/cuda/lib64:$LD_LIBRARY_PATH
```

### PyCUDA Import Error

```bash
# Reinstall PyCUDA
pip3 uninstall pycuda
pip3 install pycuda
```

### Low Hashrate

- Check GPU utilization: `nvidia-smi`
- Increase batch size
- Adjust threads per block
- Ensure no other GPU processes running

### Transaction Failed

- Ensure sufficient ETH for gas
- Check if challenge expired (updates every 600 blocks)
- Verify contract address is correct
- Try increasing gas limit

### Out of Memory

- Reduce batch size
- Close other GPU applications
- Check VRAM usage: `nvidia-smi`

## Security

⚠️ **Critical Security Practices**:

- **Never commit .env file** to git
- **Use dedicated mining wallet** with minimal ETH
- **Verify contract address** before mining
- **Keep private key secure** - never share
- **Monitor wallet activity** regularly

## Project Structure

```
nonce-miner-gpu/
├── cuda_kernels/
│   └── keccak256.cu          # CUDA kernel for keccak256
├── gpu_miner.py              # GPU miner wrapper
├── nonce_gpu_miner.py        # Main mining script
├── setup.sh                  # Setup script
├── mine.sh                   # Mining launcher
├── requirements.txt          # Python dependencies
├── .env.example              # Configuration template
└── README.md                 # This file
```

## Contract Details

- **Network**: Base (Chain ID: 8453)
- **Contract**: `0xE7bADd12bdf070e925A55A98c981f3aBAB4f20cc`
- **Token**: NONCE (ERC-20)
- **Mining**: Proof-of-work, address-bound
- **Rewards**: Start at 100 NONCE, halve every 100,000 mints
- **Max per block**: 10 mints

## Resources

- **Whitepaper**: https://nonceagent8004.com/whitepaper
- **Base Explorer**: https://basescan.org
- **Contract**: https://basescan.org/address/0xE7bADd12bdf070e925A55A98c981f3aBAB4f20cc

## Comparison: CPU vs GPU

| Metric | CPU Miner | GPU Miner (RTX 3080) |
|--------|-----------|----------------------|
| Hashrate | 10 KH/s | 100 MH/s |
| Speed | 1x | 10,000x |
| Time to solve | Hours | Seconds |
| Power usage | ~50W | ~320W |
| Cost efficiency | Low | High |

## Development

### Testing GPU Miner

```bash
python3 gpu_miner.py
```

This runs a test with easy difficulty to verify GPU setup.

### Modifying CUDA Kernel

After editing `cuda_kernels/keccak256.cu`, the kernel is automatically recompiled on next run.

## License

MIT

## Disclaimer

This is experimental software. Use at your own risk. Always:
- Test with small amounts first
- Verify contract addresses
- Monitor gas costs
- Understand mining profitability

Mining cryptocurrency requires electricity and may not always be profitable. Calculate your costs before mining.

## Support

For issues or questions:
1. Check troubleshooting section above
2. Verify GPU and CUDA setup
3. Test with `./mine.sh --test`
4. Check Base network status

---

**Happy Mining! 🚀⛏️**
