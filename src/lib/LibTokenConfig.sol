// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2026 S01 Issuer GmbH
pragma solidity ^0.8.25;

import {AssetId} from "../interface/IOffchainAssetReceiptVaultV1.sol";

bytes32 constant TOKEN_CONFIG_STORAGE_LOCATION =
    keccak256(abi.encode(uint256(keccak256("rain.storage.token-config.1")) - 1)) & ~bytes32(uint256(0xff));

/// @title LibTokenConfig
/// @notice The listing facts a vault was initialized with, read by later
/// implementations.
library LibTokenConfig {
    /// @custom:storage-location erc7201:rain.storage.token-config.1
    /// @dev Append only: live vaults hold this layout.
    struct TokenConfigStorage {
        AssetId assetId;
        string listingTicker;
        string listingName;
        bytes32 region;
    }

    function getStorage() internal pure returns (TokenConfigStorage storage) {
        bytes32 position = TOKEN_CONFIG_STORAGE_LOCATION;
        TokenConfigStorage storage tokenConfigStorage;
        assembly ("memory-safe") {
            tokenConfigStorage.slot := position
        }
        return tokenConfigStorage;
    }
}
