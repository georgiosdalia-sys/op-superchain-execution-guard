import { createPublicClient, http, formatEther, type Hex } from 'viem';
import { optimism, base, unichain } from 'viem/chains';

export interface PayloadBreakdown {
  totalBytes: number;
  zeroBytes: number;
  nonZeroBytes: number;
  estimatedDataCostUnits: number;
}

export interface NetworkCostComparison {
  network: string;
  gasPriceGwei: string;
  standaloneEstEth: string;
  guardedBatchEstEth: string;
  estSavingsEth: string;
}

/**
 * Breaks down hex calldata into zero vs non-zero bytes.
 * Non-zero bytes carry higher data weight than zero bytes.
 */
export function analyzeCalldataBytes(hexData: Hex): PayloadBreakdown {
  const clean = hexData.startsWith('0x') ? hexData.slice(2) : hexData;
  let zeroBytes = 0;
  let nonZeroBytes = 0;

  for (let i = 0; i < clean.length; i += 2) {
    const bytePair = clean.slice(i, i + 2);
    if (bytePair === '00') {
      zeroBytes += 1;
    } else {
      nonZeroBytes += 1;
    }
  }

  // Weighted data footprint indicator (zero bytes = 4 weight, non-zero bytes = 16 weight)
  const estimatedDataCostUnits = zeroBytes * 4 + nonZeroBytes * 16;

  return {
    totalBytes: zeroBytes + nonZeroBytes,
    zeroBytes,
    nonZeroBytes,
    estimatedDataCostUnits,
  };
}

/**
 * Compares estimated standalone execution cost vs guarded batch cost
 * across Superchain networks.
 */
export async function compareSuperchainExecutionCost(
  callsCount: number,
  avgActionGas = 42_000n
): Promise<NetworkCostComparison[]> {
  const safeCalls = Math.max(1, callsCount);
  const targets = [
    { chain: optimism, label: 'OP Mainnet' },
    { chain: base, label: 'Base' },
    { chain: unichain, label: 'Unichain' },
  ];

  const results: NetworkCostComparison[] = [];

  for (const item of targets) {
    try {
      const client = createPublicClient({ chain: item.chain, transport: http() });
      const gasPrice = await client.getGasPrice();

      const standaloneGas = BigInt(safeCalls) * (21_000n + avgActionGas);
      const batchedGas = 21_000n + 16_000n + BigInt(safeCalls) * avgActionGas;
      const savedGas = standaloneGas > batchedGas ? standaloneGas - batchedGas : 0n;

      results.push({
        network: item.label,
        gasPriceGwei: (Number(gasPrice) / 1e9).toFixed(4),
        standaloneEstEth: formatEther(standaloneGas * gasPrice),
        guardedBatchEstEth: formatEther(batchedGas * gasPrice),
        estSavingsEth: formatEther(savedGas * gasPrice),
      });
    } catch {
      // Skip network if RPC is temporarily unreachable
    }
  }

  return results;
}
