// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity ^0.8.0;

import {IAuthorizeV1} from "./IAuthorizeV1.sol";

/// @dev The version tag leading `OffchainAssetReceiptVault`
/// `initialize` data for `OffchainAssetReceiptVaultConfigV4`:
/// `abi.encode(TAG, config)`.
bytes32 constant OFFCHAIN_ASSET_RECEIPT_VAULT_CONFIG_V4_TAG = keccak256("OffchainAssetReceiptVaultConfigV4");

/// The config `OffchainAssetReceiptVault.initialize` takes after
/// its version tag. Deployed through an open-salt factory, the tag and config
/// are all part of the vault's address.
/// @param name As per ERC20.
/// @param symbol As per ERC20.
/// @param authority The `ConfigRegistry` authority whose binding of `rbacName`
/// is trusted for the vault's roles.
/// @param rbacName The name the RBAC binding is resolved from.
/// @param receiptBeaconName The name `authority` binds the receipt beacon to.
/// The receipt is a registry beacon proxy of it, so its address is the same
/// on every chain while each chain binds its own beacon.
/// @param metadata Opaque to the vault. Committed to by the address and
/// emitted, never decoded.
/// @param domainConfig Passed to the concrete vault's `initializeDomain`.
/// Committed to by the address.
struct OffchainAssetReceiptVaultConfigV4 {
    string name;
    string symbol;
    address authority;
    bytes32 rbacName;
    bytes32 receiptBeaconName;
    bytes metadata;
    bytes domainConfig;
}

/// @title IOffchainAssetReceiptVaultV2
/// @notice The event and config of `OffchainAssetReceiptVault`,
/// for decoders that do not need the concrete vault.
interface IOffchainAssetReceiptVaultV2 {
    /// Contract has initialized from the registry.
    /// @param sender The msg sender initializing the contract.
    /// @param config The config it was initialized with.
    /// @param owner The owner the binding resolved to.
    /// @param authorizer The authorizer the config selected from the binding.
    event OffchainAssetReceiptVaultInitializedV4(
        address sender, OffchainAssetReceiptVaultConfigV4 config, address owner, IAuthorizeV1 authorizer
    );
}
