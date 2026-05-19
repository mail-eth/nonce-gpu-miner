#!/usr/bin/env python3
"""
GPU-Accelerated NONCE Miner using CUDA
Optimized for NVIDIA RTX 3080
"""

import os
import numpy as np
import pycuda.driver as cuda
import pycuda.autoinit
from pycuda.compiler import SourceModule
import time
from pathlib import Path

class CUDAMiner:
    """CUDA-accelerated keccak256 miner"""

    def __init__(self, threads_per_block=256, batch_size=1_000_000):
        """
        Initialize CUDA miner

        Args:
            threads_per_block: CUDA threads per block (256-1024)
            batch_size: Number of nonces to test per batch
        """
        self.threads_per_block = threads_per_block
        self.batch_size = batch_size

        # Load and compile CUDA kernel
        print("Loading CUDA kernel...")
        kernel_path = Path(__file__).parent / "cuda_kernels" / "keccak256.cu"
        with open(kernel_path, 'r') as f:
            kernel_code = f.read()

        print("Compiling CUDA kernel...")
        self.module = SourceModule(kernel_code, no_extern_c=True)
        self.mine_kernel = self.module.get_function("mine_nonce_kernel")

        # Allocate GPU memory for results
        self.d_result = cuda.mem_alloc(8)  # uint64_t
        self.d_found = cuda.mem_alloc(4)   # int

        print(f"✓ CUDA initialized")
        print(f"  Threads per block: {threads_per_block}")
        print(f"  Batch size: {batch_size:,}")

        # Get GPU info
        device = cuda.Device(0)
        print(f"  GPU: {device.name()}")
        print(f"  Compute Capability: {device.compute_capability()}")
        print(f"  Total Memory: {device.total_memory() / 1024**3:.1f} GB")

    def mine_batch(self, challenge: bytes, address: bytes, difficulty: int, start_nonce: int) -> tuple:
        """
        Mine a batch of nonces on GPU

        Args:
            challenge: 32-byte challenge from contract
            address: 20-byte miner address
            difficulty: Difficulty target as integer
            start_nonce: Starting nonce for this batch

        Returns:
            (found: bool, nonce: int, hashes_computed: int)
        """
        # Convert difficulty integer to 32-byte big-endian array
        difficulty_bytes = difficulty.to_bytes(32, byteorder='big')

        # Prepare input data
        challenge_np = np.frombuffer(challenge, dtype=np.uint8)
        address_np = np.frombuffer(address, dtype=np.uint8)
        difficulty_np = np.frombuffer(difficulty_bytes, dtype=np.uint8)

        # Allocate GPU memory for inputs
        d_challenge = cuda.mem_alloc(challenge_np.nbytes)
        d_address = cuda.mem_alloc(address_np.nbytes)
        d_difficulty = cuda.mem_alloc(difficulty_np.nbytes)

        # Copy data to GPU
        cuda.memcpy_htod(d_challenge, challenge_np)
        cuda.memcpy_htod(d_address, address_np)
        cuda.memcpy_htod(d_difficulty, difficulty_np)

        # Reset result flags
        cuda.memset_d32(self.d_result, 0, 2)  # Clear 8 bytes
        cuda.memset_d32(self.d_found, 0, 1)   # Clear 4 bytes

        # Calculate grid dimensions
        blocks = (self.batch_size + self.threads_per_block - 1) // self.threads_per_block

        # Launch kernel
        start_time = time.time()

        self.mine_kernel(
            d_challenge,
            d_address,
            d_difficulty,
            np.uint64(start_nonce),
            np.uint64(self.batch_size),
            self.d_result,
            self.d_found,
            block=(self.threads_per_block, 1, 1),
            grid=(blocks, 1)
        )

        # Wait for completion
        cuda.Context.synchronize()
        elapsed = time.time() - start_time

        # Get results
        found = np.zeros(1, dtype=np.int32)
        result_nonce = np.zeros(1, dtype=np.uint64)

        cuda.memcpy_dtoh(found, self.d_found)
        cuda.memcpy_dtoh(result_nonce, self.d_result)

        # Free GPU memory
        d_challenge.free()
        d_address.free()
        d_difficulty.free()

        hashrate = self.batch_size / elapsed if elapsed > 0 else 0

        return (bool(found[0]), int(result_nonce[0]), self.batch_size, hashrate)

    def mine_until_solution(self, challenge: bytes, address: bytes, difficulty: int,
                           max_attempts: int = None) -> tuple:
        """
        Mine until solution is found

        Args:
            challenge: 32-byte challenge
            address: 20-byte miner address
            difficulty: Difficulty target
            max_attempts: Maximum nonces to try (None = unlimited)

        Returns:
            (found: bool, nonce: int, total_hashes: int, elapsed_time: float)
        """
        start_nonce = 0
        total_hashes = 0
        start_time = time.time()

        print(f"\nMining with GPU...")
        print(f"Challenge: {challenge.hex()[:16]}...")
        print(f"Difficulty: {difficulty}")

        while True:
            # Check if we've exceeded max attempts
            if max_attempts and total_hashes >= max_attempts:
                elapsed = time.time() - start_time
                return (False, 0, total_hashes, elapsed)

            # Mine batch
            found, nonce, hashes, hashrate = self.mine_batch(
                challenge, address, difficulty, start_nonce
            )

            total_hashes += hashes
            elapsed = time.time() - start_time
            avg_hashrate = total_hashes / elapsed if elapsed > 0 else 0

            print(f"  Batch: {total_hashes:,} hashes | "
                  f"Rate: {hashrate/1e6:.2f} MH/s | "
                  f"Avg: {avg_hashrate/1e6:.2f} MH/s", end='\r')

            if found:
                print(f"\n✓ Solution found!")
                print(f"  Nonce: {nonce}")
                print(f"  Total hashes: {total_hashes:,}")
                print(f"  Time: {elapsed:.2f}s")
                print(f"  Average hashrate: {avg_hashrate/1e6:.2f} MH/s")
                return (True, nonce, total_hashes, elapsed)

            start_nonce += self.batch_size

    def __del__(self):
        """Cleanup GPU resources"""
        try:
            if hasattr(self, 'd_result'):
                self.d_result.free()
            if hasattr(self, 'd_found'):
                self.d_found.free()
        except:
            pass


def test_gpu_miner():
    """Test GPU miner with sample data"""
    print("="*60)
    print("GPU Miner Test")
    print("="*60)

    # Initialize miner
    miner = CUDAMiner(threads_per_block=256, batch_size=1_000_000)

    # Test data
    challenge = bytes.fromhex("1234567890abcdef" * 4)  # 32 bytes
    address = bytes.fromhex("742d35Cc6634C0532925a3b844Bc9e7595f0bEb0")  # 20 bytes

    # Easy difficulty for testing
    difficulty = 2**248  # Very easy

    print("\nTest mining with easy difficulty...")
    found, nonce, hashes, elapsed = miner.mine_until_solution(
        challenge, address, difficulty, max_attempts=10_000_000
    )

    if found:
        print(f"\n✓ Test passed!")
        print(f"  Performance: {hashes/elapsed/1e6:.2f} MH/s")
    else:
        print(f"\n✗ No solution found in {hashes:,} attempts")

    print("\n" + "="*60)


if __name__ == "__main__":
    test_gpu_miner()
