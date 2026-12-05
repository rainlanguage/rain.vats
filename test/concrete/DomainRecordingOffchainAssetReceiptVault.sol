// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVault} from "../../src/abstract/OffchainAssetReceiptVault.sol";
import {IAuthorizeV1} from "../../src/interface/IAuthorizeV1.sol";

/// `OffchainAssetReceiptVault` whose `initializeDomain` emits what it was
/// given and the vault state it saw.
contract DomainRecordingOffchainAssetReceiptVault is OffchainAssetReceiptVault {
    event DomainInitialized(bytes domainConfig, address owner, IAuthorizeV1 authorizer, address receipt);

    function initializeDomain(bytes memory domainConfig) internal override {
        emit DomainInitialized(domainConfig, owner(), this.authorizer(), address(receipt()));
    }
}
