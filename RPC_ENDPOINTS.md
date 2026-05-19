# RPC Endpoints for Base Network

## Recommended RPC Providers

### 1. dRPC (Recommended - No API Key)
```
https://base.drpc.org
```
- ✅ Free tier available
- ✅ No API key required
- ✅ Good reliability
- ✅ Rate limits: Generous

### 2. Alchemy (Best Performance)
```
https://base-mainnet.g.alchemy.com/v2/YOUR_API_KEY
```
- ✅ Excellent reliability
- ✅ Fast response times
- ✅ Free tier: 300M compute units/month
- ⚠️ Requires API key (free signup)

**Get API key**: https://www.alchemy.com/

### 3. Public Base RPC (Fallback)
```
https://mainnet.base.org
```
- ✅ No setup required
- ⚠️ May have rate limits
- ⚠️ Can be slower during high traffic

## Configuration

Edit `.env` file:

```bash
# For dRPC (recommended)
BASE_RPC_URL=https://base.drpc.org

# For Alchemy (best performance)
BASE_RPC_URL=https://base-mainnet.g.alchemy.com/v2/YOUR_API_KEY

# For public RPC (fallback)
BASE_RPC_URL=https://mainnet.base.org
```

## Testing RPC

Test RPC connection:

```bash
curl -X POST https://base.drpc.org \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}'
```

Should return current block number.

## Rate Limits

| Provider | Free Tier | Rate Limit |
|----------|-----------|------------|
| dRPC | Yes | ~100 req/s |
| Alchemy | Yes | 300M CU/month |
| Public | Yes | ~10 req/s |

## Recommendations

**For GPU Mining:**
- Use **dRPC** or **Alchemy** for best results
- Public RPC may hit rate limits during intensive mining
- Consider multiple RPC endpoints for failover

**Setup Multiple RPCs:**

You can modify the miner to try multiple RPCs if one fails:

```python
RPC_ENDPOINTS = [
    "https://base.drpc.org",
    "https://mainnet.base.org",
]
```
