// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVaultAuthorizerV1Test} from "test/abstract/OffchainAssetReceiptVaultAuthorizerV1Test.sol";
import {OffchainAssetReceiptVaultAuthorizerV1} from "src/concrete/authorize/OffchainAssetReceiptVaultAuthorizerV1.sol";
import {TestCloneFactory} from "rain-factory-0.2.40/src/test/TestCloneFactory.sol";

contract OffchainAssetReceiptVaultAuthorizerV1SetTransferRestrictedTest is OffchainAssetReceiptVaultAuthorizerV1Test {
    function newAuthorizer(address initialAdmin) internal returns (OffchainAssetReceiptVaultAuthorizerV1) {
        return OffchainAssetReceiptVaultAuthorizerV1(
            new TestCloneFactory()
                .cloneDeterministic(
                    address(new OffchainAssetReceiptVaultAuthorizerV1()), authorizerInitData(initialAdmin), bytes32(0)
                )
        );
    }

    function testSetTransferRestrictedOnlyRestrictTransfer(address initialAdmin, address restrictor, address account)
        external
    {
        vm.assume(initialAdmin != address(0));
        checkSetTransferRestricted(newAuthorizer(initialAdmin), initialAdmin, restrictor, account);
    }

    function testRestrictTransferAdministeredByRestrictTransferAdmin(address initialAdmin, address account) external {
        vm.assume(initialAdmin != address(0));
        checkRestrictTransferRoleAdmin(newAuthorizer(initialAdmin), initialAdmin, account);
    }
}
