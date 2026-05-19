#!/bin/bash
# NONCE GPU Miner Setup Script
# For NVIDIA RTX 3080 on Ubuntu/Debian

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}=================================="
echo "  NONCE GPU Miner Setup"
echo "  RTX 3080 Optimized"
echo "==================================${NC}"
echo ""

# Check if running as root
if [ "$EUID" -eq 0 ]; then
    echo -e "${RED}⚠ Warning: Running as root${NC}"
    echo "It's recommended to run as regular user"
    echo ""
fi

# Function to check command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check Python 3
echo -e "${BLUE}[1/7] Checking Python...${NC}"
if command_exists python3; then
    PYTHON_VERSION=$(python3 --version | cut -d' ' -f2)
    echo -e "${GREEN}✓ Python 3 found: $PYTHON_VERSION${NC}"
else
    echo -e "${RED}✗ Python 3 not found${NC}"
    echo "Installing Python 3..."
    sudo apt-get update
    sudo apt-get install -y python3 python3-pip python3-dev
fi

# Check CUDA
echo ""
echo -e "${BLUE}[2/7] Checking CUDA...${NC}"
if command_exists nvcc; then
    CUDA_VERSION=$(nvcc --version | grep "release" | awk '{print $5}' | cut -d',' -f1)
    echo -e "${GREEN}✓ CUDA found: $CUDA_VERSION${NC}"
else
    echo -e "${RED}✗ CUDA toolkit not found${NC}"
    echo ""
    echo "CUDA toolkit is required for GPU mining."
    echo "Please install CUDA toolkit 12.x from:"
    echo "https://developer.nvidia.com/cuda-downloads"
    echo ""
    echo "For Ubuntu/Debian:"
    echo "  wget https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2204/x86_64/cuda-keyring_1.1-1_all.deb"
    echo "  sudo dpkg -i cuda-keyring_1.1-1_all.deb"
    echo "  sudo apt-get update"
    echo "  sudo apt-get install -y cuda-toolkit-12-2"
    echo ""
    read -p "Continue without CUDA? (y/N) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# Check NVIDIA driver
echo ""
echo -e "${BLUE}[3/7] Checking NVIDIA driver...${NC}"
if command_exists nvidia-smi; then
    echo -e "${GREEN}✓ NVIDIA driver found${NC}"
    nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv,noheader
else
    echo -e "${RED}✗ NVIDIA driver not found${NC}"
    echo "Please install NVIDIA drivers first"
    exit 1
fi

# Install system dependencies
echo ""
echo -e "${BLUE}[4/7] Installing system dependencies...${NC}"
if command_exists apt-get; then
    echo "Installing build tools..."
    sudo apt-get update
    sudo apt-get install -y \
        build-essential \
        python3-pip \
        python3-dev \
        git \
        wget \
        curl
    echo -e "${GREEN}✓ System dependencies installed${NC}"
else
    echo -e "${YELLOW}⚠ apt-get not found, skipping system packages${NC}"
    echo "Please ensure you have: gcc, g++, make, python3-dev"
fi

# Install Python dependencies
echo ""
echo -e "${BLUE}[5/7] Installing Python dependencies...${NC}"
if [ -f "requirements.txt" ]; then
    echo "Installing from requirements.txt..."
    pip3 install --upgrade pip
    pip3 install -r requirements.txt
    echo -e "${GREEN}✓ Python dependencies installed${NC}"
else
    echo -e "${YELLOW}⚠ requirements.txt not found${NC}"
    echo "Installing core dependencies..."
    pip3 install --upgrade pip
    pip3 install web3 pycuda numpy eth-account hexbytes
    echo -e "${GREEN}✓ Core dependencies installed${NC}"
fi

# Setup environment file
echo ""
echo -e "${BLUE}[6/7] Setting up environment...${NC}"
if [ ! -f ".env" ]; then
    if [ -f ".env.example" ]; then
        cp .env.example .env
        echo -e "${GREEN}✓ Created .env from template${NC}"
        echo -e "${YELLOW}⚠ Please edit .env and add your private key${NC}"
    else
        echo "Creating .env file..."
        cat > .env << 'EOF'
# NONCE GPU Miner Configuration
PRIVATE_KEY=your_private_key_here
BASE_RPC_URL=https://mainnet.base.org
NONCE_CONTRACT_ADDRESS=0xE7bADd12bdf070e925A55A98c981f3aBAB4f20cc
EOF
        echo -e "${GREEN}✓ Created .env file${NC}"
        echo -e "${YELLOW}⚠ Please edit .env and add your private key${NC}"
    fi
else
    echo -e "${GREEN}✓ .env file already exists${NC}"
fi

# Test GPU setup
echo ""
echo -e "${BLUE}[7/7] Testing GPU setup...${NC}"
python3 << 'PYEOF'
import sys

try:
    import pycuda.driver as cuda
    import pycuda.autoinit

    device = cuda.Device(0)
    print(f"✓ GPU detected: {device.name()}")
    print(f"  Compute Capability: {device.compute_capability()}")
    print(f"  Total Memory: {device.total_memory() / 1024**3:.1f} GB")
    print(f"  Multiprocessors: {device.get_attribute(cuda.device_attribute.MULTIPROCESSOR_COUNT)}")

except ImportError as e:
    print(f"✗ PyCUDA import failed: {e}")
    print("  Try: pip3 install pycuda")
    sys.exit(1)
except Exception as e:
    print(f"✗ GPU test failed: {e}")
    sys.exit(1)
PYEOF

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ GPU test passed${NC}"
else
    echo -e "${RED}✗ GPU test failed${NC}"
    echo "Please check CUDA installation"
fi

# Summary
echo ""
echo -e "${BLUE}=================================="
echo "  Setup Complete!"
echo "==================================${NC}"
echo ""
echo "Next steps:"
echo "  1. Edit .env and add your private key"
echo "  2. Ensure you have ETH on Base network for gas"
echo "  3. Run: ./mine.sh"
echo ""
echo "Optional: Test GPU miner first"
echo "  python3 gpu_miner.py"
echo ""
echo -e "${YELLOW}⚠ Security reminder:${NC}"
echo "  - Never commit .env file"
echo "  - Use a dedicated mining wallet"
echo "  - Keep minimal ETH in wallet"
echo ""
