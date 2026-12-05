// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVault, AssetId} from "../../src/abstract/OffchainAssetReceiptVault.sol";
import {LibSecurity} from "../../src/lib/LibSecurity.sol";

/// `OffchainAssetReceiptVault` made concrete for the tests, in an ISIN domain.
contract TestOffchainAssetReceiptVault is OffchainAssetReceiptVault {
    function assetIdWellFormed(AssetId memory id) internal pure override returns (bool) {
        return id.kind == keccak256("ISIN") && LibSecurity.isinWellFormed(id.id);
    }
}
