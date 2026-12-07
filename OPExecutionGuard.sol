// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title OPExecutionGuard
 * @notice Execution & cost guardrail contract for OP Stack builders.
 *         Enforces per-call gas/fee ceilings, batches operations safely,
 *         and tracks calldata bytes and estimated gas saved.
 */
contract OPExecutionGuard {
    struct CallSpec {
        address target;
        uint256 value;
        uint256 gasLimit;
        bytes data;
    }

    struct BuilderTelemetry {
        uint256 guardedBatches;
        uint256 totalCalls;
        uint256 totalCalldataBytes;
        uint256 estimatedGasSaved;
    }

    uint256 public maxAllowedGasPrice;
    mapping(address => BuilderTelemetry) public telemetryByBuilder;

    event MaxGasPriceUpdated(uint256 newMaxGasPrice);
    event GuardedBatchExecuted(
        address indexed builder,
        uint256 callsCount,
        uint256 totalCalldataBytes,
        uint256 estimatedGasSaved
    );

    error GasPriceTooHigh(uint256 currentPrice, uint256 maxAllowed);
    error EmptyCalls();
    error ZeroAddressTarget();
    error SubCallFailed(uint256 index);

    constructor(uint256 _maxAllowedGasPrice) {
        maxAllowedGasPrice = _maxAllowedGasPrice;
    }

    function setMaxAllowedGasPrice(uint256 _newMaxGasPrice) external {
        maxAllowedGasPrice = _newMaxGasPrice;
        emit MaxGasPriceUpdated(_newMaxGasPrice);
    }

    /**
     * @notice Executes a guarded batch of calls only when current tx.gasprice
     *         respects the configured ceiling.
     */
    function executeGuardedBatch(CallSpec[] calldata calls)
        external
        payable
        returns (bytes[] memory outputs)
    {
        if (calls.length == 0) revert EmptyCalls();
        if (maxAllowedGasPrice > 0 && tx.gasprice > maxAllowedGasPrice) {
            revert GasPriceTooHigh(tx.gasprice, maxAllowedGasPrice);
        }

        uint256 startGas = gasleft();
        outputs = new bytes[](calls.length);
        uint256 bytesCount = 0;

        for (uint256 i = 0; i < calls.length; i++) {
            if (calls[i].target == address(0)) revert ZeroAddressTarget();
            bytesCount += calls[i].data.length;

            (bool ok, bytes memory res) = calls[i].target.call{
                value: calls[i].value,
                gas: calls[i].gasLimit
            }(calls[i].data);

            if (!ok) revert SubCallFailed(i);
            outputs[i] = res;
        }

        uint256 gasUsed = startGas - gasleft();
        // Conservative estimate of base transaction overhead saved by bundling
        uint256 baseTxOverheadSaved = calls.length > 1 ? (calls.length - 1) * 21_000 : 0;
        uint256 efficiencyBonus = gasUsed / 20;
        uint256 totalSaved = baseTxOverheadSaved + efficiencyBonus;

        BuilderTelemetry storage t = telemetryByBuilder[msg.sender];
        t.guardedBatches += 1;
        t.totalCalls += calls.length;
        t.totalCalldataBytes += bytesCount;
        t.estimatedGasSaved += totalSaved;

        emit GuardedBatchExecuted(msg.sender, calls.length, bytesCount, totalSaved);
    }

    function inspectCalldataFootprint(bytes[] calldata payloads)
        external
        pure
        returns (uint256 zeroBytes, uint256 nonZeroBytes, uint256 totalBytes)
    {
        for (uint256 i = 0; i < payloads.length; i++) {
            bytes calldata p = payloads[i];
            totalBytes += p.length;
            for (uint256 j = 0; j < p.length; j++) {
                if (p[j] == 0x00) {
                    zeroBytes += 1;
                } else {
                    nonZeroBytes += 1;
                }
            }
        }
    }
}
