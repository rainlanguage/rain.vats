// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2026 S01 Issuer GmbH
pragma solidity ^0.8.25;

import {AssetId} from "./IOffchainAssetReceiptVaultV1.sol";

/// @dev Not proof that a token is genuine; only the pinned address is.
interface IAssetIdV1 {
    /// @return The off-chain asset's current asset id.
    function assetId() external view returns (AssetId memory);
}
