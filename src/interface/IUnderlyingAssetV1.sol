// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity ^0.8.25;

/// @title IUnderlyingAssetV1
/// @notice The ticker, name and ISIN of the off-chain asset a receipt vault
/// tokenizes, set by the vault owner.
interface IUnderlyingAssetV1 {
    /// @notice Emitted when the underlying is set.
    /// @param sender The caller that set the values.
    /// @param oldTicker `underlyingTicker()` before the update.
    /// @param oldName `underlyingName()` before the update.
    /// @param oldIsin `underlyingIsin()` before the update.
    /// @param newTicker `underlyingTicker()` after the update.
    /// @param newName `underlyingName()` after the update.
    /// @param newIsin `underlyingIsin()` after the update.
    event UnderlyingSet(
        address indexed sender,
        string oldTicker,
        string oldName,
        string oldIsin,
        string newTicker,
        string newName,
        string newIsin
    );

    /// @notice The underlying ticker, e.g. "NVDA". Empty when unset.
    /// @return The ticker.
    function underlyingTicker() external view returns (string memory);

    /// @notice The underlying asset's name, e.g. "NVIDIA Corporation". Empty
    /// when unset.
    /// @return The name.
    function underlyingName() external view returns (string memory);

    /// @notice The underlying asset's ISIN. Empty when unset.
    /// @return The ISIN.
    function underlyingIsin() external view returns (string memory);

    /// @notice The `block.timestamp` the underlying was last set at. Zero when
    /// unset.
    /// @return The timestamp.
    function underlyingTimestamp() external view returns (uint256);

    /// @notice Sets the underlying ticker, name and ISIN. Owner only. Reverts
    /// with `MalformedUnderlyingTicker`, `MalformedUnderlyingName` or
    /// `MalformedUnderlyingIsin` on a refused value.
    /// @param newTicker The underlying ticker.
    /// @param newName The underlying asset's name.
    /// @param newIsin The underlying asset's ISIN.
    function setUnderlying(string calldata newTicker, string calldata newName, string calldata newIsin) external;

    /// @notice Sets the underlying ticker, keeping the current name and ISIN,
    /// as `setUnderlying` does.
    /// @param newTicker The underlying ticker.
    function setUnderlyingTicker(string calldata newTicker) external;

    /// @notice Sets the underlying name, keeping the current ticker and ISIN,
    /// as `setUnderlying` does.
    /// @param newName The underlying asset's name.
    function setUnderlyingName(string calldata newName) external;

    /// @notice Sets the underlying ISIN, keeping the current ticker and name,
    /// as `setUnderlying` does.
    /// @param newIsin The underlying asset's ISIN.
    function setUnderlyingIsin(string calldata newIsin) external;
}
