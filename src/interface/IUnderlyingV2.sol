// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity ^0.8.25;

import {AssetId} from "./IOffchainAssetReceiptVaultV1.sol";

/// @title IUnderlyingV2
/// @notice The ticker, name and asset id of the off-chain asset a receipt
/// vault tokenizes.
interface IUnderlyingV2 {
    /// @notice Emitted when the underlying override is set.
    /// @param sender The caller that set the values.
    /// @param oldTicker `underlyingTicker()` before the update.
    /// @param oldName `underlyingName()` before the update.
    /// @param oldAssetId `assetId()` before the update.
    /// @param newTicker The override ticker after the update.
    /// @param newName The override name after the update.
    /// @param newAssetId The override asset id after the update.
    event UnderlyingSet(
        address indexed sender,
        string oldTicker,
        string oldName,
        AssetId oldAssetId,
        string newTicker,
        string newName,
        AssetId newAssetId
    );

    /// @notice The underlying ticker, e.g. "NVDA".
    /// @return The ticker.
    function underlyingTicker() external view returns (string memory);

    /// @notice The underlying asset's name, e.g. "NVIDIA Corporation".
    /// @return The name.
    function underlyingName() external view returns (string memory);

    /// @notice Sets this token's underlying ticker, name and asset id
    /// override, stamped with `block.timestamp`. Callable by the vault owner
    /// only. Reverts with `MalformedUnderlyingTicker`, `MalformedUnderlyingName`
    /// or `MalformedUnderlyingAssetId` on a refused value.
    /// @param newTicker The underlying ticker, e.g. "NVDA".
    /// @param newName The underlying asset's name, e.g. "NVIDIA Corporation".
    /// @param newAssetId The underlying asset's current asset id.
    function setUnderlying(string calldata newTicker, string calldata newName, AssetId calldata newAssetId) external;

    /// @notice Sets this token's underlying ticker override, keeping the
    /// current `underlyingName()` and `assetId()`, as `setUnderlying` does.
    /// @param newTicker The underlying ticker, e.g. "NVDA".
    function setUnderlyingTicker(string calldata newTicker) external;

    /// @notice Sets this token's underlying name override, keeping the
    /// current `underlyingTicker()` and `assetId()`, as `setUnderlying` does.
    /// @param newName The underlying asset's name, e.g. "NVIDIA Corporation".
    function setUnderlyingName(string calldata newName) external;

    /// @notice Sets this token's underlying asset id override, keeping the
    /// current `underlyingTicker()` and `underlyingName()`, as
    /// `setUnderlying` does.
    /// @param newAssetId The underlying asset's current asset id.
    function setUnderlyingAssetId(AssetId calldata newAssetId) external;
}
