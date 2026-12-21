// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVaultTest} from "test/abstract/OffchainAssetReceiptVaultTest.sol";

import {
    OffchainAssetReceiptVaultAuthorizerV1,
    CERTIFY_ADMIN,
    CONFISCATE_SHARES_ADMIN,
    CONFISCATE_RECEIPT_ADMIN,
    DEPOSIT_ADMIN,
    WITHDRAW_ADMIN,
    RESTRICT_TRANSFER_ADMIN,
    CERTIFY,
    CONFISCATE_SHARES,
    CONFISCATE_RECEIPT,
    DEPOSIT,
    WITHDRAW,
    RESTRICT_TRANSFER,
    ZeroInitialAdmin
} from "src/concrete/authorize/OffchainAssetReceiptVaultAuthorizerV1.sol";
import {TestCloneFactory} from "rain-factory-0.2.40/src/test/TestCloneFactory.sol";
import {Initializable} from "@openzeppelin-contracts-upgradeable-5.7.0/proxy/utils/Initializable.sol";

contract OffchainAssetReceiptVaultAuthorizerV1ConstructTest is OffchainAssetReceiptVaultTest {
    function testOffchainAssetReceiptVaultAuthorizerV1Construct(address initialAdmin) external {
        OffchainAssetReceiptVaultAuthorizerV1 authorizer = new OffchainAssetReceiptVaultAuthorizerV1();
        bytes memory initData = authorizerInitData(initialAdmin);

        vm.expectRevert(abi.encodeWithSelector(Initializable.InvalidInitialization.selector));
        authorizer.initialize(initData);
    }

    function testOffchainAssetReceiptVaultAuthorizerV1Initialize(address initialAdmin, bytes32 badRole) external {
        vm.assume(initialAdmin != address(0));
        vm.assume(badRole != CERTIFY_ADMIN);
        vm.assume(badRole != CONFISCATE_SHARES_ADMIN);
        vm.assume(badRole != CONFISCATE_RECEIPT_ADMIN);
        vm.assume(badRole != DEPOSIT_ADMIN);
        vm.assume(badRole != WITHDRAW_ADMIN);
        vm.assume(badRole != RESTRICT_TRANSFER_ADMIN);
        vm.assume(badRole != CERTIFY);
        vm.assume(badRole != CONFISCATE_SHARES);
        vm.assume(badRole != CONFISCATE_RECEIPT);
        vm.assume(badRole != DEPOSIT);
        vm.assume(badRole != WITHDRAW);
        vm.assume(badRole != RESTRICT_TRANSFER);

        OffchainAssetReceiptVaultAuthorizerV1 authorizerImplementation = new OffchainAssetReceiptVaultAuthorizerV1();

        bytes memory initData = authorizerInitData(initialAdmin);

        vm.expectRevert(abi.encodeWithSelector(Initializable.InvalidInitialization.selector));
        authorizerImplementation.initialize(initData);

        TestCloneFactory factory = new TestCloneFactory();

        OffchainAssetReceiptVaultAuthorizerV1 authorizer = OffchainAssetReceiptVaultAuthorizerV1(
            factory.cloneDeterministic(address(authorizerImplementation), initData, bytes32(0))
        );

        vm.assertTrue(authorizer.hasRole(CERTIFY_ADMIN, initialAdmin));
        vm.assertTrue(authorizer.hasRole(CONFISCATE_SHARES_ADMIN, initialAdmin));
        vm.assertTrue(authorizer.hasRole(CONFISCATE_RECEIPT_ADMIN, initialAdmin));
        vm.assertTrue(authorizer.hasRole(DEPOSIT_ADMIN, initialAdmin));
        vm.assertTrue(authorizer.hasRole(WITHDRAW_ADMIN, initialAdmin));
        vm.assertTrue(authorizer.hasRole(RESTRICT_TRANSFER_ADMIN, initialAdmin));

        vm.assertTrue(!authorizer.hasRole(CERTIFY, initialAdmin));
        vm.assertTrue(!authorizer.hasRole(CONFISCATE_SHARES, initialAdmin));
        vm.assertTrue(!authorizer.hasRole(CONFISCATE_RECEIPT, initialAdmin));
        vm.assertTrue(!authorizer.hasRole(DEPOSIT, initialAdmin));
        vm.assertTrue(!authorizer.hasRole(WITHDRAW, initialAdmin));
        vm.assertTrue(!authorizer.hasRole(RESTRICT_TRANSFER, initialAdmin));
        vm.assertTrue(!authorizer.hasRole(badRole, initialAdmin));
    }

    function testOffchainAssetReceiptVaultAuthorizerV1InitializeZeroAdmin() external {
        OffchainAssetReceiptVaultAuthorizerV1 authorizerImplementation = new OffchainAssetReceiptVaultAuthorizerV1();

        bytes memory initData = authorizerInitData(address(0));

        TestCloneFactory factory = new TestCloneFactory();

        vm.expectRevert(ZeroInitialAdmin.selector);
        OffchainAssetReceiptVaultAuthorizerV1(
            factory.cloneDeterministic(address(authorizerImplementation), initData, bytes32(0))
        );
    }
}
