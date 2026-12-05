// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity ^0.8.0;

import {IAuthorizeV1} from "./IAuthorizeV1.sol";

/// @dev The version tag leading `OffchainAssetReceiptVault`
/// `initialize` data: `abi.encode(TAG, config)`. An implementation rejects a
/// tag it does not know, so data written for a later implementation reverts on
/// an earlier one instead of being misread.
bytes32 constant OFFCHAIN_ASSET_RECEIPT_VAULT_CONFIG_V3_TAG = keccak256("OffchainAssetReceiptVaultConfigV3");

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
struct OffchainAssetReceiptVaultConfigV3 {
    string name;
    string symbol;
    address authority;
    bytes32 rbacName;
    bytes32 receiptBeaconName;
    bytes metadata;
}

/// @title IOffchainAssetReceiptVaultV1
/// @notice The event and config of `OffchainAssetReceiptVault`,
/// for decoders that do not need the concrete vault.
interface IOffchainAssetReceiptVaultV1 {
    /// Contract has initialized from the registry.
    /// @param sender The msg sender initializing the contract.
    /// @param config The config it was initialized with.
    /// @param owner The owner the binding resolved to.
    /// @param authorizer The authorizer the config selected from the binding.
    event OffchainAssetReceiptVaultInitializedV3(
        address sender, OffchainAssetReceiptVaultConfigV3 config, address owner, IAuthorizeV1 authorizer
    );

    /// As per `OffchainAssetReceiptVaultInitializedV3`, for V4 config.
    /// @param sender The msg sender initializing the contract.
    /// @param config The config it was initialized with.
    /// @param owner The owner the binding resolved to.
    /// @param authorizer The authorizer the config selected from the binding.
    event OffchainAssetReceiptVaultInitializedV4(
        address sender, OffchainAssetReceiptVaultConfigV4 config, address owner, IAuthorizeV1 authorizer
    );
}

/// @dev The version tag for `OffchainAssetReceiptVaultConfigV4` data.
bytes32 constant OFFCHAIN_ASSET_RECEIPT_VAULT_CONFIG_V4_TAG = keccak256("OffchainAssetReceiptVaultConfigV4");

/// @dev Append only: init data and storage hold the ordinal.
enum AssetIdKind {
    ISIN
}

struct AssetId {
    AssetIdKind kind;
    string id;
}

/// `OffchainAssetReceiptVaultConfigV3` plus the listing facts, which
/// `initialize` validates and stores.
/// @param name As per ERC20.
/// @param symbol As per ERC20.
/// @param authority As per `OffchainAssetReceiptVaultConfigV3`.
/// @param rbacName As per `OffchainAssetReceiptVaultConfigV3`.
/// @param receiptBeaconName As per `OffchainAssetReceiptVaultConfigV3`.
/// @param metadata As per `OffchainAssetReceiptVaultConfigV3`.
/// @param assetId The token's starting asset id.
/// @param listingTicker The ticker at listing, e.g. "MSTR".
/// @param listingName The issuer name at listing.
struct OffchainAssetReceiptVaultConfigV4 {
    string name;
    string symbol;
    address authority;
    bytes32 rbacName;
    bytes32 receiptBeaconName;
    bytes metadata;
    AssetId assetId;
    string listingTicker;
    string listingName;
}
