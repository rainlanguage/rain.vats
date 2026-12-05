// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVault, AssetId} from "../../src/abstract/OffchainAssetReceiptVault.sol";

/// `OffchainAssetReceiptVault` in a test domain that accepts only 12 byte FIGI
/// ids.
contract FigiOffchainAssetReceiptVault is OffchainAssetReceiptVault {
    function assetIdWellFormed(AssetId memory id) internal pure override returns (bool) {
        return id.kind == keccak256("FIGI") && bytes(id.id).length == 12;
    }
}
