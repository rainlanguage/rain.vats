// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVault} from "../../src/abstract/OffchainAssetReceiptVault.sol";

error DomainRefused(bytes domainConfig);

/// `OffchainAssetReceiptVault` whose `initializeDomain` refuses every config.
contract DomainRefusingOffchainAssetReceiptVault is OffchainAssetReceiptVault {
    function initializeDomain(bytes memory domainConfig) internal pure override {
        if (domainConfig.length > 0) {
            revert DomainRefused(domainConfig);
        }
    }
}
