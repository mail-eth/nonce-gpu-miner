#!/usr/bin/env python3
"""
NONCE GPU Miner - Main Script
GPU-accelerated mining for NONCE token on Base network
"""

import os
import sys
import time
import argparse
from web3 import Web3
from eth_account import Account
from gpu_miner import CUDAMiner

# Base network configuration
BASE_RPC_ENDPOINTS = [
    "https://base.drpc.org",                    # dRPC (recommended)
    "https://mainnet.base.org",                 # Public Base RPC
]
NONCE_CONTRACT_ADDRESS = "0xE7bADd12bdf070e925A55A98c981f3aBAB4f20cc"

# Contract ABI
NONCE_ABI = [
    {
        "inputs": [],
        "name": "miningState",
        "outputs": [
            {"name": "era", "type": "uint256"},
            {"name": "reward", "type": "uint256"},
            {"name": "difficulty", "type": "uint256"},
            {"name": "minted", "type": "uint256"},
            {"name": "remaining", "type": "uint256"},
            {"name": "epoch", "type": "uint256"},
            {"name": "epochBlocksLeft_", "type": "uint256"}
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [{"name": "miner", "type": "address"}],
        "name": "getChallenge",
        "outputs": [{"name": "", "type": "bytes32"}],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [{"name": "nonce", "type": "uint256"}],
        "name": "mine",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    }
]


class NonceGPUMiner:
    """NONCE token miner with GPU acceleration"""

    def __init__(self, private_key: str, rpc_url: str = None,
                 threads_per_block: int = 256, batch_size: int = 10_000_000):
        """
        Initialize GPU miner

        Args:
            private_key: Wallet private key
            rpc_url: Base network RPC URL (or None to use default endpoints)
            threads_per_block: CUDA threads per block
            batch_size: Nonces per GPU batch
        """
        print("="*70)
        print("NONCE GPU MINER - RTX 3080 Optimized")
        print("="*70)

        # Initialize Web3 with RPC failover
        print("\nConnecting to Base network...")

        if rpc_url:
            # Use provided RPC
            self.rpc_endpoints = [rpc_url]
        else:
            # Use default endpoints with failover
            self.rpc_endpoints = BASE_RPC_ENDPOINTS.copy()

        self.w3 = self._connect_web3()

        if not self.w3 or not self.w3.is_connected():
            raise Exception(f"Failed to connect to any RPC endpoint")

        # Setup account
        self.account = Account.from_key(private_key)
        self.address = self.account.address
        self.address_bytes = bytes.fromhex(self.address[2:])

        # Setup contract
        self.contract = self.w3.eth.contract(
            address=Web3.to_checksum_address(NONCE_CONTRACT_ADDRESS),
            abi=NONCE_ABI
        )

        balance = self.w3.eth.get_balance(self.address) / 1e18

        print(f"✓ Connected to Base network")
        print(f"✓ Mining address: {self.address}")
        print(f"✓ Balance: {balance:.4f} ETH")

        if balance < 0.001:
            print(f"⚠ Warning: Low ETH balance. Need ETH for gas fees!")

        # Initialize GPU miner
        print("\nInitializing GPU miner...")
        self.gpu_miner = CUDAMiner(
            threads_per_block=threads_per_block,
            batch_size=batch_size
        )

        print("\n" + "="*70)

    def _connect_web3(self):
        """Connect to Web3 with RPC failover"""
        for rpc in self.rpc_endpoints:
            try:
                print(f"Trying RPC: {rpc}")
                w3 = Web3(Web3.HTTPProvider(rpc, request_kwargs={'timeout': 30}))

                if w3.is_connected():
                    # Test with a simple call
                    block = w3.eth.block_number
                    print(f"✓ Connected to {rpc}")
                    print(f"✓ Current block: {block:,}")
                    self.current_rpc = rpc
                    return w3

            except Exception as e:
                print(f"✗ Failed to connect to {rpc}: {e}")
                continue

        return None

    def get_mining_state(self):
        """Fetch current mining state from contract"""
        try:
            result = self.contract.functions.miningState().call()
            return {
                'era': result[0],
                'reward': result[1],
                'difficulty': result[2],
                'minted': result[3],
                'remaining': result[4],
                'epoch': result[5],
                'epoch_blocks_left': result[6]
            }
        except Exception as e:
            print(f"✗ Error fetching mining state: {e}")
            return None

    def get_challenge(self):
        """Fetch address-specific mining challenge"""
        try:
            challenge = self.contract.functions.getChallenge(self.address).call()
            return bytes(challenge)
        except Exception as e:
            print(f"✗ Error fetching challenge: {e}")
            return None

    def submit_solution(self, nonce: int) -> bool:
        """Submit mining solution to contract"""
        try:
            print(f"\nSubmitting solution to contract...")

            # Build transaction
            tx = self.contract.functions.mine(nonce).build_transaction({
                'from': self.address,
                'nonce': self.w3.eth.get_transaction_count(self.address),
                'gas': 250000,
                'maxFeePerGas': self.w3.eth.gas_price * 2,
                'maxPriorityFeePerGas': self.w3.eth.max_priority_fee,
            })

            # Sign transaction
            signed_tx = self.account.sign_transaction(tx)

            # Send transaction
            tx_hash = self.w3.eth.send_raw_transaction(signed_tx.raw_transaction)
            print(f"Transaction sent: {tx_hash.hex()}")
            print(f"Explorer: https://basescan.org/tx/{tx_hash.hex()}")

            # Wait for confirmation
            print("Waiting for confirmation...")
            receipt = self.w3.eth.wait_for_transaction_receipt(tx_hash, timeout=180)

            if receipt['status'] == 1:
                gas_used = receipt['gasUsed']
                gas_price = receipt['effectiveGasPrice']
                gas_cost = gas_used * gas_price / 1e18

                print(f"✓ Mining successful!")
                print(f"  Block: {receipt['blockNumber']}")
                print(f"  Gas used: {gas_used:,}")
                print(f"  Gas cost: {gas_cost:.6f} ETH")
                return True
            else:
                print(f"✗ Transaction failed")
                return False

        except Exception as e:
            print(f"✗ Error submitting solution: {e}")
            return False

    def calculate_profitability(self, mining_state: dict) -> dict:
        """Calculate mining profitability"""
        reward_nonce = mining_state['reward'] / 1e18
        difficulty = mining_state['difficulty']

        # Estimate hashes needed (very rough estimate)
        # Average hashes = difficulty / (2^256)
        estimated_hashes = difficulty / (2**255)  # Rough approximation

        # Estimate time with GPU (assume 100 MH/s for RTX 3080)
        hashrate = 100_000_000  # 100 MH/s
        estimated_time = estimated_hashes / hashrate

        # Estimate gas cost (rough)
        gas_price = self.w3.eth.gas_price
        estimated_gas_cost = 250000 * gas_price / 1e18

        return {
            'reward_nonce': reward_nonce,
            'estimated_time_seconds': estimated_time,
            'estimated_gas_cost_eth': estimated_gas_cost,
            'difficulty': difficulty
        }

    def mine_loop(self, max_iterations: int = None):
        """Main mining loop"""
        iteration = 0
        successful_mines = 0
        total_hashes = 0
        total_time = 0

        print("\n" + "="*70)
        print("STARTING GPU MINING")
        print("="*70)
        print("\nPress Ctrl+C to stop\n")

        try:
            while max_iterations is None or iteration < max_iterations:
                iteration += 1
                print(f"\n{'='*70}")
                print(f"Mining Iteration #{iteration}")
                print(f"{'='*70}")

                # Get mining state
                mining_state = self.get_mining_state()
                if not mining_state:
                    print("Failed to fetch mining state, retrying in 10s...")
                    time.sleep(10)
                    continue

                # Get challenge
                challenge = self.get_challenge()
                if not challenge:
                    print("Failed to fetch challenge, retrying in 10s...")
                    time.sleep(10)
                    continue

                # Display mining info
                print(f"\nMining State:")
                print(f"  Era: {mining_state['era']}")
                print(f"  Reward: {mining_state['reward'] / 1e18:.2f} NONCE")
                print(f"  Difficulty: {mining_state['difficulty']}")
                print(f"  Remaining: {mining_state['remaining'] / 1e18:,.0f} NONCE")
                print(f"  Challenge: {challenge.hex()[:32]}...")

                # Calculate profitability
                profit = self.calculate_profitability(mining_state)
                print(f"\nProfitability Estimate:")
                print(f"  Reward: {profit['reward_nonce']:.2f} NONCE")
                print(f"  Est. time: {profit['estimated_time_seconds']:.1f}s")
                print(f"  Est. gas: {profit['estimated_gas_cost_eth']:.6f} ETH")

                # Mine with GPU
                found, nonce, hashes, elapsed = self.gpu_miner.mine_until_solution(
                    challenge=challenge,
                    address=self.address_bytes,
                    difficulty=mining_state['difficulty']
                )

                total_hashes += hashes
                total_time += elapsed

                if found:
                    # Submit solution
                    if self.submit_solution(nonce):
                        successful_mines += 1
                        print(f"\n✓ Total successful mines: {successful_mines}/{iteration}")
                    else:
                        print(f"\n✗ Submission failed")
                else:
                    print(f"\n✗ No solution found")

                # Brief pause before next iteration
                print(f"\nWaiting 3s before next iteration...")
                time.sleep(3)

        except KeyboardInterrupt:
            print("\n\n" + "="*70)
            print("Mining stopped by user")
            print("="*70)

        # Final statistics
        print(f"\nFinal Statistics:")
        print(f"  Iterations: {iteration}")
        print(f"  Successful mines: {successful_mines}")
        print(f"  Success rate: {successful_mines/iteration*100:.1f}%")
        print(f"  Total hashes: {total_hashes:,}")
        print(f"  Total time: {total_time:.1f}s")
        if total_time > 0:
            print(f"  Average hashrate: {total_hashes/total_time/1e6:.2f} MH/s")
        print("\n" + "="*70)


def main():
    parser = argparse.ArgumentParser(description='NONCE GPU Miner')
    parser.add_argument('--private-key', type=str, help='Private key')
    parser.add_argument('--rpc', type=str, help='Base RPC URL (default: auto-select with failover)')
    parser.add_argument('--iterations', type=int, help='Max iterations')
    parser.add_argument('--threads', type=int, default=256, help='CUDA threads per block')
    parser.add_argument('--batch-size', type=int, default=10_000_000, help='Batch size')

    args = parser.parse_args()

    # Get private key
    private_key = args.private_key or os.getenv('PRIVATE_KEY')
    if not private_key:
        print("Error: Private key required")
        print("Use --private-key or set PRIVATE_KEY env var")
        sys.exit(1)

    if private_key.startswith('0x'):
        private_key = private_key[2:]

    try:
        miner = NonceGPUMiner(
            private_key=private_key,
            rpc_url=args.rpc,
            threads_per_block=args.threads,
            batch_size=args.batch_size
        )
        miner.mine_loop(max_iterations=args.iterations)
    except Exception as e:
        print(f"\n✗ Fatal error: {e}")
        import traceback
        traceback.print_exc()
        sys.exit(1)


if __name__ == "__main__":
    main()
