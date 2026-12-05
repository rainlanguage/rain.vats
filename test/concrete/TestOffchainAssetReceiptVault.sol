// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVault} from "../../src/abstract/OffchainAssetReceiptVault.sol";

/// `OffchainAssetReceiptVault` made concrete for the tests.
contract TestOffchainAssetReceiptVault is OffchainAssetReceiptVault {
    function initializeDomain(bytes memory) internal override {}
}
