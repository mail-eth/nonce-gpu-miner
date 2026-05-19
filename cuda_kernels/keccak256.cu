/*
 * CUDA Keccak256 Implementation for NONCE Mining
 * Optimized for NVIDIA RTX 3080
 */

#include <cuda_runtime.h>
#include <stdint.h>

// Keccak round constants
__constant__ uint64_t keccak_round_constants[24] = {
    0x0000000000000001ULL, 0x0000000000008082ULL, 0x800000000000808aULL,
    0x8000000080008000ULL, 0x000000000000808bULL, 0x0000000080000001ULL,
    0x8000000080008081ULL, 0x8000000000008009ULL, 0x000000000000008aULL,
    0x0000000000000088ULL, 0x0000000080008009ULL, 0x000000008000000aULL,
    0x000000008000808bULL, 0x800000000000008bULL, 0x8000000000008089ULL,
    0x8000000000008003ULL, 0x8000000000008002ULL, 0x8000000000000080ULL,
    0x000000000000800aULL, 0x800000008000000aULL, 0x8000000080008081ULL,
    0x8000000000008080ULL, 0x0000000080000001ULL, 0x8000000080008008ULL
};

// Rotation offsets
__constant__ int keccak_rotc[24] = {
    1, 3, 6, 10, 15, 21, 28, 36, 45, 55, 2, 14,
    27, 41, 56, 8, 25, 43, 62, 18, 39, 61, 20, 44
};

// Pi lane indices
__constant__ int keccak_piln[24] = {
    10, 7, 11, 17, 18, 3, 5, 16, 8, 21, 24, 4,
    15, 23, 19, 13, 12, 2, 20, 14, 22, 9, 6, 1
};

// Rotate left operation
__device__ __forceinline__ uint64_t rotl64(uint64_t x, int n) {
    return (x << n) | (x >> (64 - n));
}

// Keccak-f[1600] permutation
__device__ void keccak_f1600(uint64_t state[25]) {
    uint64_t bc[5], t;

    for (int round = 0; round < 24; round++) {
        // Theta
        bc[0] = state[0] ^ state[5] ^ state[10] ^ state[15] ^ state[20];
        bc[1] = state[1] ^ state[6] ^ state[11] ^ state[16] ^ state[21];
        bc[2] = state[2] ^ state[7] ^ state[12] ^ state[17] ^ state[22];
        bc[3] = state[3] ^ state[8] ^ state[13] ^ state[18] ^ state[23];
        bc[4] = state[4] ^ state[9] ^ state[14] ^ state[19] ^ state[24];

        for (int i = 0; i < 5; i++) {
            t = bc[(i + 4) % 5] ^ rotl64(bc[(i + 1) % 5], 1);
            for (int j = 0; j < 25; j += 5) {
                state[j + i] ^= t;
            }
        }

        // Rho and Pi
        t = state[1];
        for (int i = 0; i < 24; i++) {
            int j = keccak_piln[i];
            bc[0] = state[j];
            state[j] = rotl64(t, keccak_rotc[i]);
            t = bc[0];
        }

        // Chi
        for (int j = 0; j < 25; j += 5) {
            for (int i = 0; i < 5; i++) {
                bc[i] = state[j + i];
            }
            for (int i = 0; i < 5; i++) {
                state[j + i] ^= (~bc[(i + 1) % 5]) & bc[(i + 2) % 5];
            }
        }

        // Iota
        state[0] ^= keccak_round_constants[round];
    }
}

// Keccak256 hash function
__device__ void keccak256(const uint8_t* input, size_t input_len, uint8_t* output) {
    uint64_t state[25] = {0};

    // Absorb phase
    size_t rate = 136; // 1088 bits / 8
    size_t offset = 0;

    while (input_len >= rate) {
        for (size_t i = 0; i < rate / 8; i++) {
            uint64_t word = 0;
            for (int j = 0; j < 8; j++) {
                word |= ((uint64_t)input[offset + i * 8 + j]) << (8 * j);
            }
            state[i] ^= word;
        }
        keccak_f1600(state);
        input_len -= rate;
        offset += rate;
    }

    // Pad and absorb final block
    uint8_t temp[136] = {0};
    for (size_t i = 0; i < input_len; i++) {
        temp[i] = input[offset + i];
    }
    temp[input_len] = 0x01;
    temp[rate - 1] |= 0x80;

    for (size_t i = 0; i < rate / 8; i++) {
        uint64_t word = 0;
        for (int j = 0; j < 8; j++) {
            word |= ((uint64_t)temp[i * 8 + j]) << (8 * j);
        }
        state[i] ^= word;
    }
    keccak_f1600(state);

    // Squeeze phase (output 32 bytes)
    for (int i = 0; i < 4; i++) {
        for (int j = 0; j < 8; j++) {
            output[i * 8 + j] = (state[i] >> (8 * j)) & 0xFF;
        }
    }
}

// Compare hash with difficulty target
__device__ bool check_difficulty(const uint8_t* hash, const uint8_t* difficulty) {
    for (int i = 0; i < 32; i++) {
        if (hash[i] < difficulty[i]) return true;
        if (hash[i] > difficulty[i]) return false;
    }
    return false;
}

// Main mining kernel - processes batch of nonces in parallel
__global__ void mine_nonce_kernel(
    const uint8_t* challenge,      // 32 bytes
    const uint8_t* miner_address,  // 20 bytes
    const uint8_t* difficulty,     // 32 bytes (as big-endian)
    uint64_t start_nonce,
    uint64_t batch_size,
    uint64_t* result_nonce,        // Output: winning nonce
    int* found                     // Output: 1 if found, 0 otherwise
) {
    uint64_t idx = blockIdx.x * blockDim.x + threadIdx.x;

    if (idx >= batch_size) return;

    uint64_t nonce = start_nonce + idx;

    // Construct input: challenge (32) + address (20) + nonce (32) = 84 bytes
    uint8_t input[84];

    // Copy challenge
    for (int i = 0; i < 32; i++) {
        input[i] = challenge[i];
    }

    // Copy address
    for (int i = 0; i < 20; i++) {
        input[32 + i] = miner_address[i];
    }

    // Copy nonce (big-endian, 32 bytes)
    for (int i = 0; i < 32; i++) {
        input[52 + i] = (nonce >> (8 * (31 - i))) & 0xFF;
    }

    // Compute hash
    uint8_t hash[32];
    keccak256(input, 84, hash);

    // Check if hash meets difficulty
    if (check_difficulty(hash, difficulty)) {
        atomicExch((unsigned long long*)result_nonce, (unsigned long long)nonce);
        atomicExch(found, 1);
    }
}

// Host function to launch kernel
extern "C" {
    cudaError_t launch_mine_kernel(
        const uint8_t* d_challenge,
        const uint8_t* d_address,
        const uint8_t* d_difficulty,
        uint64_t start_nonce,
        uint64_t batch_size,
        uint64_t* d_result,
        int* d_found,
        int threads_per_block
    ) {
        int blocks = (batch_size + threads_per_block - 1) / threads_per_block;

        mine_nonce_kernel<<<blocks, threads_per_block>>>(
            d_challenge,
            d_address,
            d_difficulty,
            start_nonce,
            batch_size,
            d_result,
            d_found
        );

        return cudaGetLastError();
    }
}
