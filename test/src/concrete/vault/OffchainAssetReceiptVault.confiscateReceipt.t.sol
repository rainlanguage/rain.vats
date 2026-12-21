// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {
    OffchainAssetReceiptVault,
    CONFISCATE_RECEIPT,
    DEPOSIT,
    CERTIFY
} from "src/abstract/OffchainAssetReceiptVault.sol";
import {OffchainAssetReceiptVaultTest, Vm} from "test/abstract/OffchainAssetReceiptVaultTest.sol";
import {Receipt as ReceiptContract} from "src/concrete/receipt/Receipt.sol";
import {LibUniqueAddressesGenerator} from "../../../lib/LibUniqueAddressesGenerator.sol";
import {
    OffchainAssetReceiptVaultAuthorizerV1,
    ConfiscateeNotRestricted
} from "src/concrete/authorize/OffchainAssetReceiptVaultAuthorizerV1.sol";
import {Math} from "@openzeppelin-contracts-5.7.0/utils/math/Math.sol";

contract ConfiscateReceiptTest is OffchainAssetReceiptVaultTest {
    using Math for uint256;

    /// Checks that confiscateReceipt balances don't change or do change as expected
    function checkConfiscateReceipt(
        OffchainAssetReceiptVault vault,
        ReceiptContract receipt,
        address alice,
        address bob,
        uint256 id,
        uint256 targetAmount,
        bytes memory data
    ) internal {
        uint256 initialBalanceAlice = receipt.balanceOf(alice, id);
        uint256 initialBalanceBob = receipt.balanceOf(bob, id);
        bool expectNoChange = initialBalanceAlice == 0;
        uint256 expectedChange = targetAmount.min(initialBalanceAlice);

        // Prank as Bob for the transaction
        vm.startPrank(bob);

        if (!expectNoChange) {
            vm.expectEmit(false, false, false, true);
            emit OffchainAssetReceiptVault.ConfiscateReceipt(bob, alice, id, targetAmount, expectedChange, data);
        }

        vault.confiscateReceipt(alice, id, targetAmount, data);

        uint256 balanceAfterAlice = receipt.balanceOf(alice, id);
        uint256 balanceAfterBob = receipt.balanceOf(bob, id);

        bool balancesChanged = initialBalanceAlice == balanceAfterAlice && initialBalanceBob == balanceAfterBob;
        if (!expectNoChange) {
            balancesChanged = balanceAfterAlice == initialBalanceAlice - expectedChange
                && balanceAfterBob == initialBalanceBob + expectedChange;
        }

        assertTrue(balancesChanged, expectNoChange ? "Balances should not change" : "Balances should change");

        vm.stopPrank();
    }

    /// Test to checks ConfiscateReceipt does not change balances on zero balance
    function testConfiscateReceiptOnZeroBalance(
        uint256 aliceSeed,
        uint256 bobSeed,
        string memory shareName,
        string memory shareSymbol,
        bytes memory data,
        uint256 id,
        uint256 targetAmount
    ) external {
        vm.assume(targetAmount > 0);

        (address alice, address bob) = LibUniqueAddressesGenerator.generateUniqueAddresses(vm, aliceSeed, bobSeed);

        id = bound(id, 0, type(uint256).max);

        // Start recording logs
        vm.recordLogs();
        OffchainAssetReceiptVault vault = createVault(alice, shareName, shareSymbol);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        ReceiptContract receipt = getReceipt(logs);

        // Prank as Alice to grant role
        vm.startPrank(alice);

        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(CONFISCATE_RECEIPT, bob);

        restrictTransfer(vault, alice, alice);
        checkConfiscateReceipt(vault, receipt, alice, bob, id, targetAmount, data);
    }

    /// Test to checks ConfiscateReceipt
    function testConfiscateReceiptBasic(
        uint256 aliceSeed,
        uint256 bobSeed,
        uint256 assets,
        string memory shareName,
        string memory shareSymbol,
        bytes memory data,
        uint256 certifyUntil,
        uint256 blockNumber,
        bool forceUntil,
        uint256 targetAmount
    ) external {
        vm.assume(targetAmount > 0);

        (address alice, address bob) = LibUniqueAddressesGenerator.generateUniqueAddresses(vm, aliceSeed, bobSeed);

        blockNumber = bound(blockNumber, 0, type(uint256).max);
        vm.roll(blockNumber);

        certifyUntil = bound(certifyUntil, 1, type(uint32).max);

        // Assume that assets is less than uint256 max
        assets = bound(assets, 1, type(uint256).max);

        // Start recording logs
        vm.recordLogs();
        OffchainAssetReceiptVault vault = createVault(alice, shareName, shareSymbol);
        Vm.Log[] memory logs = vm.getRecordedLogs();

        // Prank as Alice to set roles
        vm.startPrank(alice);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(CONFISCATE_RECEIPT, bob);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(DEPOSIT, bob);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(CERTIFY, bob);

        // Prank as Bob for transactions
        vm.startPrank(bob);

        // Call the certify function
        vault.certify(certifyUntil, forceUntil, data);

        vault.deposit(assets, alice, 0, data);

        restrictTransfer(vault, alice, alice);
        checkConfiscateReceipt(vault, getReceipt(logs), alice, bob, 1, targetAmount, data);
        vm.stopPrank();
    }

    function setUpConfiscateReceipt(address alice, address bob, uint256 assets, bool isCertificationExpired)
        internal
        returns (OffchainAssetReceiptVault vault, ReceiptContract receipt)
    {
        vm.warp(1000);
        vm.recordLogs();
        vault = createVault(alice, "foo", "bar");
        Vm.Log[] memory logs = vm.getRecordedLogs();
        receipt = getReceipt(logs);

        vm.startPrank(alice);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(CONFISCATE_RECEIPT, bob);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(DEPOSIT, alice);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(CERTIFY, alice);
        vault.certify(2000, false, "");
        if (assets > 0) {
            vault.deposit(assets, alice, 0, "");
        }
        vm.stopPrank();

        if (isCertificationExpired) {
            vm.warp(3000);
        }
    }

    /// A `CONFISCATE_RECEIPT` holder alone cannot take receipts from a holder
    /// in good standing, certified or not, at any balance including zero.
    function testConfiscateReceiptUnrestrictedReverts(
        uint256 aliceSeed,
        uint256 bobSeed,
        uint256 assets,
        uint256 targetAmount,
        bool isCertificationExpired
    ) external {
        (address alice, address bob) = LibUniqueAddressesGenerator.generateUniqueAddresses(vm, aliceSeed, bobSeed);
        assets = bound(assets, 0, type(uint128).max);
        targetAmount = bound(targetAmount, 1, type(uint256).max);
        (OffchainAssetReceiptVault vault, ReceiptContract receipt) =
            setUpConfiscateReceipt(alice, bob, assets, isCertificationExpired);

        vm.prank(bob);
        vm.expectRevert(abi.encodeWithSelector(ConfiscateeNotRestricted.selector, alice));
        vault.confiscateReceipt(alice, 1, targetAmount, "");

        assertEq(receipt.balanceOf(alice, 1), assets);
        assertEq(receipt.balanceOf(bob, 1), 0);
    }

    /// Confiscation of a restricted holder succeeds, certified or not.
    function testConfiscateReceiptRestricted(
        uint256 aliceSeed,
        uint256 bobSeed,
        uint256 assets,
        uint256 targetAmount,
        bool isCertificationExpired
    ) external {
        (address alice, address bob) = LibUniqueAddressesGenerator.generateUniqueAddresses(vm, aliceSeed, bobSeed);
        assets = bound(assets, 1, type(uint128).max);
        targetAmount = bound(targetAmount, 1, type(uint256).max);
        (OffchainAssetReceiptVault vault, ReceiptContract receipt) =
            setUpConfiscateReceipt(alice, bob, assets, isCertificationExpired);

        restrictTransfer(vault, alice, alice);

        uint256 expected = targetAmount.min(assets);
        vm.prank(bob);
        assertEq(vault.confiscateReceipt(alice, 1, targetAmount, ""), expected);

        assertEq(receipt.balanceOf(alice, 1), assets - expected);
        assertEq(receipt.balanceOf(bob, 1), expected);
    }
}
