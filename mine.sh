#!/bin/bash
# NONCE GPU Miner Launcher

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}=================================="
echo "  NONCE GPU Miner"
echo "  RTX 3080 Edition"
echo "==================================${NC}"
echo ""

# Load environment and export variables properly
if [ -f .env ]; then
    echo "Loading environment..."
    set -a
    source .env
    set +a
fi

# Disable tcmalloc to avoid CUDA compilation issues
export LD_PRELOAD=""

# Check private key
if [ -z "$PRIVATE_KEY" ] || [ "$PRIVATE_KEY" = "your_private_key_here" ]; then
    echo -e "${RED}✗ Private key not configured${NC}"
    echo ""
    echo "Please set your private key in .env file"
    exit 1
fi

echo -e "${GREEN}✓ Configuration loaded${NC}"
echo ""

# Parse arguments
RPC_URL=""
ITERATIONS=""
THREADS=""
BATCH_SIZE=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --rpc)
            RPC_URL="$2"
            shift 2
            ;;
        --iterations)
            ITERATIONS="$2"
            shift 2
            ;;
        --threads)
            THREADS="$2"
            shift 2
            ;;
        --batch-size)
            BATCH_SIZE="$2"
            shift 2
            ;;
        --test)
            echo "Running GPU test..."
            python3 gpu_miner.py
            exit $?
            ;;
        --help)
            echo "Usage: ./mine.sh [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  --rpc URL          Custom Base RPC URL"
            echo "  --iterations N     Max mining iterations"
            echo "  --threads N        CUDA threads per block (default: 256)"
            echo "  --batch-size N     Nonces per batch (default: 10M)"
            echo "  --test             Test GPU setup"
            echo "  --help             Show this help"
            echo ""
            exit 0
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            exit 1
            ;;
    esac
done

# Build command
CMD="python3 nonce_gpu_miner.py"

[ -n "$RPC_URL" ] && CMD="$CMD --rpc $RPC_URL"
[ -n "$ITERATIONS" ] && CMD="$CMD --iterations $ITERATIONS"
[ -n "$THREADS" ] && CMD="$CMD --threads $THREADS"
[ -n "$BATCH_SIZE" ] && CMD="$CMD --batch-size $BATCH_SIZE"

# Start mining
echo "Starting GPU miner..."
echo "Command: $CMD"
echo ""
echo -e "${YELLOW}Press Ctrl+C to stop${NC}"
echo ""

exec $CMD
