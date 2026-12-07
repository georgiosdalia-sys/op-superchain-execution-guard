# OP Superchain Execution Guard

An open-source public good toolkit focused on **execution guardrails, calldata byte inspection, and batch cost efficiency** for builders on the Optimism Superchain.

## Core Modules
- **`OPExecutionGuard.sol`**: Solidity contract enforcing gas price ceilings (`maxAllowedGasPrice`), safe batch execution with explicit error handling, calldata zero/non-zero byte inspection, and per-builder telemetry.
- **`calldataCostAnalyzer.ts`**: TypeScript utility inspecting calldata byte composition (`0x00` vs non-zero bytes) and comparing estimated transaction costs across OP Stack networks.

## Roadmap
1. Deploy and verify `OPExecutionGuard.sol` on **OP Sepolia** testnet.
2. Add automated tests and concrete benchmark scenarios for multi-call workflows.
3. Gather feedback from Optimism builders and governance participants for future grant / Retro Funding cycles.

## License
MIT License — see [LICENSE](LICENSE).
