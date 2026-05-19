#!/bin/bash
# NONCE GPU Miner - Remote Deployment Script
# Run this on your RTX 3080 server

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================"
echo "  NONCE GPU Miner - Remote Setup"
echo "  RTX 3080 Server Deployment"
echo "========================================${NC}"
echo ""

# Check if running on correct server
echo -e "${BLUE}[1/8] Checking environment...${NC}"
if command -v nvidia-smi >/dev/null 2>&1; then
    echo -e "${GREEN}✓ NVIDIA GPU detected${NC}"
    nvidia-smi --query-gpu=name,memory.total --format=csv,noheader
else
    echo -e "${RED}✗ No NVIDIA GPU found${NC}"
    exit 1
fi

# Update system
echo ""
echo -e "${BLUE}[2/8] Updating system...${NC}"
apt-get update -qq
echo -e "${GREEN}✓ System updated${NC}"

# Install CUDA if needed
echo ""
echo -e "${BLUE}[3/8] Checking CUDA...${NC}"
if command -v nvcc >/dev/null 2>&1; then
    CUDA_VERSION=$(nvcc --version | grep "release" | awk '{print $5}' | cut -d',' -f1)
    echo -e "${GREEN}✓ CUDA found: $CUDA_VERSION${NC}"
else
    echo -e "${YELLOW}Installing CUDA toolkit...${NC}"
    apt-get install -y cuda-toolkit-12-2
    export PATH=/usr/local/cuda-12.2/bin:$PATH
    export LD_LIBRARY_PATH=/usr/local/cuda-12.2/lib64:$LD_LIBRARY_PATH
    echo -e "${GREEN}✓ CUDA installed${NC}"
fi

# Install Python dependencies
echo ""
echo -e "${BLUE}[4/8] Installing Python dependencies...${NC}"
apt-get install -y python3 python3-pip python3-dev build-essential nano
pip3 install --upgrade pip
echo -e "${GREEN}✓ Python tools installed (nano included)${NC}"

# Install Python packages
echo ""
echo -e "${BLUE}[5/8] Installing Python packages...${NC}"
echo "Installing compatible versions..."
pip3 install 'numpy<2' web3 eth-account hexbytes
pip3 install pycuda
echo -e "${GREEN}✓ Python packages installed${NC}"

# Setup environment
echo ""
echo -e "${BLUE}[6/8] Setting up environment...${NC}"

# Add CUDA to PATH permanently
if ! grep -q "cuda" ~/.bashrc; then
    echo 'export PATH=/usr/local/cuda/bin:$PATH' >> ~/.bashrc
    echo 'export LD_LIBRARY_PATH=/usr/local/cuda/lib64:$LD_LIBRARY_PATH' >> ~/.bashrc
    echo -e "${GREEN}✓ CUDA paths added to .bashrc${NC}"
fi

# Create .env if not exists
if [ ! -f ".env" ]; then
    cat > .env << 'EOF'
PRIVATE_KEY=your_private_key_here
BASE_RPC_URL=https://base.drpc.org
NONCE_CONTRACT_ADDRESS=0xE7bADd12bdf070e925A55A98c981f3aBAB4f20cc
CUDA_THREADS_PER_BLOCK=256
CUDA_BATCH_SIZE=10000000
EOF
    echo -e "${GREEN}✓ Created .env file${NC}"
    echo -e "${YELLOW}⚠ IMPORTANT: Edit .env and add your private key!${NC}"
else
    echo -e "${GREEN}✓ .env file exists${NC}"
fi

# Make scripts executable
echo ""
echo -e "${BLUE}[7/8] Setting permissions...${NC}"
chmod +x mine.sh setup.sh 2>/dev/null || true
echo -e "${GREEN}✓ Scripts are executable${NC}"

# Test GPU
echo ""
echo -e "${BLUE}[8/8] Testing GPU setup...${NC}"
python3 << 'PYEOF'
import sys
try:
    import pycuda.driver as cuda
    import pycuda.autoinit
    device = cuda.Device(0)
    print(f"✓ GPU: {device.name()}")
    print(f"  Compute: {device.compute_capability()}")
    print(f"  Memory: {device.total_memory() / 1024**3:.1f} GB")
except Exception as e:
    print(f"✗ GPU test failed: {e}")
    sys.exit(1)
PYEOF

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ GPU test passed${NC}"
else
    echo -e "${RED}✗ GPU test failed${NC}"
    exit 1
fi

# Final instructions
echo ""
echo -e "${BLUE}========================================"
echo "  Setup Complete!"
echo "========================================${NC}"
echo ""
echo -e "${GREEN}Next steps:${NC}"
echo "  1. Edit .env file:"
echo "     ${YELLOW}nano .env${NC}"
echo ""
echo "  2. Add your private key to .env"
echo ""
echo "  3. Start mining:"
echo "     ${YELLOW}./mine.sh${NC}"
echo ""
echo -e "${YELLOW}⚠ Security:${NC}"
echo "  - Use dedicated wallet"
echo "  - Keep minimal ETH for gas"
echo "  - Never share private key"
echo ""
