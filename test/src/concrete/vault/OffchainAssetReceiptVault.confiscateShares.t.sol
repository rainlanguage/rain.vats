// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {
    OffchainAssetReceiptVault,
    CONFISCATE_SHARES,
    DEPOSIT,
    CERTIFY
} from "src/abstract/OffchainAssetReceiptVault.sol";
import {OffchainAssetReceiptVaultTest} from "test/abstract/OffchainAssetReceiptVaultTest.sol";
import {LibUniqueAddressesGenerator} from "../../../lib/LibUniqueAddressesGenerator.sol";
import {
    OffchainAssetReceiptVaultAuthorizerV1,
    ConfiscateeNotRestricted
} from "src/concrete/authorize/OffchainAssetReceiptVaultAuthorizerV1.sol";
import {Math} from "@openzeppelin-contracts-5.7.0/utils/math/Math.sol";

contract ConfiscateSharesTest is OffchainAssetReceiptVaultTest {
    using Math for uint256;

    /// Checks that confiscateShares balances don't change or do change as expected
    function checkConfiscateShares(
        OffchainAssetReceiptVault vault,
        address alice,
        address bob,
        uint256 targetAmount,
        bytes memory data
    ) internal {
        uint256 initialBalanceAlice = vault.balanceOf(alice);
        uint256 initialBalanceBob = vault.balanceOf(bob);
        bool expectNoChange = initialBalanceAlice == 0;

        uint256 expectedChange = initialBalanceAlice.min(targetAmount);
        if (!expectNoChange) {
            vm.expectEmit(false, false, false, true);
            emit OffchainAssetReceiptVault.ConfiscateShares(bob, alice, targetAmount, expectedChange, data);
        }

        vault.confiscateShares(alice, targetAmount, data);

        uint256 balanceAfterAlice = vault.balanceOf(alice);
        uint256 balanceAfterBob = vault.balanceOf(bob);

        bool balancesChanged = initialBalanceAlice == balanceAfterAlice && initialBalanceBob == balanceAfterBob;
        if (!expectNoChange) {
            balancesChanged = balanceAfterAlice == initialBalanceAlice - expectedChange
                && balanceAfterBob == initialBalanceBob + expectedChange;
        }

        assertTrue(balancesChanged, expectNoChange ? "Balances should not change" : "Balances should change");
    }

    /// Test to checks ConfiscateShares does not change balances on zero balance
    function testConfiscateSharesOnZeroBalance(
        uint256 aliceSeed,
        uint256 bobSeed,
        string memory shareName,
        string memory shareSymbol,
        bytes memory data,
        uint256 balance,
        uint256 targetAmount,
        uint256 minShareRatio
    ) external {
        vm.assume(targetAmount > 0);

        (address alice, address bob) = LibUniqueAddressesGenerator.generateUniqueAddresses(vm, aliceSeed, bobSeed);

        minShareRatio = bound(minShareRatio, 0, 1e18);

        // Bound balance from 1 so depositing does not revert with ZeroAssetsAmount
        balance = bound(balance, 1, type(uint256).max);

        vm.assume(alice != bob);

        OffchainAssetReceiptVault vault = createVault(alice, shareName, shareSymbol);

        // Prank as Alice to set role
        vm.startPrank(alice);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(CONFISCATE_SHARES, bob);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(DEPOSIT, bob);

        // Prank as Bob for tranactions
        vm.startPrank(bob);

        // Deposit to increase bob's balance
        vault.deposit(balance, bob, minShareRatio, data);

        restrictTransfer(vault, alice, alice);
        vm.startPrank(bob);
        checkConfiscateShares(vault, alice, bob, targetAmount, data);

        vm.stopPrank();
    }

    /// Test to check ConfiscateShares
    function testConfiscateSharesBasic(
        uint256 aliceSeed,
        uint256 bobSeed,
        uint256 minShareRatio,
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

        minShareRatio = bound(minShareRatio, 0, 1e18);
        (address alice, address bob) = LibUniqueAddressesGenerator.generateUniqueAddresses(vm, aliceSeed, bobSeed);

        blockNumber = bound(blockNumber, 0, type(uint256).max);
        vm.roll(blockNumber);

        certifyUntil = bound(certifyUntil, 1, type(uint32).max);

        vm.assume(alice != bob);

        OffchainAssetReceiptVault vault = createVault(alice, shareName, shareSymbol);

        // Prank as Alice to set roles
        vm.startPrank(alice);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(CONFISCATE_SHARES, bob);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(DEPOSIT, bob);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(CERTIFY, bob);

        // Prank as Bob for transactions
        vm.startPrank(bob);

        // Call the certify function
        vault.certify(certifyUntil, forceUntil, data);

        // Assume that assets is less than uint256 max
        assets = bound(assets, 1, type(uint256).max);

        vault.deposit(assets, alice, minShareRatio, data);

        restrictTransfer(vault, alice, alice);
        vm.startPrank(bob);
        checkConfiscateShares(vault, alice, bob, targetAmount, data);
        vm.stopPrank();
    }

    /// A `CONFISCATE_SHARES` holder alone cannot take shares from a holder in
    /// good standing, certified or not, at any balance including zero.
    function testConfiscateSharesUnrestrictedReverts(
        uint256 aliceSeed,
        uint256 bobSeed,
        uint256 assets,
        uint256 targetAmount,
        bool isCertificationExpired
    ) external {
        (address alice, address bob) = LibUniqueAddressesGenerator.generateUniqueAddresses(vm, aliceSeed, bobSeed);
        assets = bound(assets, 0, type(uint128).max);
        targetAmount = bound(targetAmount, 1, type(uint256).max);

        vm.warp(1000);
        OffchainAssetReceiptVault vault = createVault(alice, "foo", "bar");

        vm.startPrank(alice);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(CONFISCATE_SHARES, bob);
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

        vm.prank(bob);
        vm.expectRevert(abi.encodeWithSelector(ConfiscateeNotRestricted.selector, alice));
        vault.confiscateShares(alice, targetAmount, "");

        assertEq(vault.balanceOf(alice), assets);
        assertEq(vault.balanceOf(bob), 0);
    }

    /// Confiscation of a restricted holder succeeds, certified or not.
    function testConfiscateSharesRestricted(
        uint256 aliceSeed,
        uint256 bobSeed,
        uint256 assets,
        uint256 targetAmount,
        bool isCertificationExpired
    ) external {
        (address alice, address bob) = LibUniqueAddressesGenerator.generateUniqueAddresses(vm, aliceSeed, bobSeed);
        assets = bound(assets, 1, type(uint128).max);
        targetAmount = bound(targetAmount, 1, type(uint256).max);

        vm.warp(1000);
        OffchainAssetReceiptVault vault = createVault(alice, "foo", "bar");

        vm.startPrank(alice);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(CONFISCATE_SHARES, bob);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(DEPOSIT, alice);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(CERTIFY, alice);
        vault.certify(2000, false, "");
        vault.deposit(assets, alice, 0, "");
        vm.stopPrank();

        if (isCertificationExpired) {
            vm.warp(3000);
        }
        restrictTransfer(vault, alice, alice);

        uint256 expected = assets.min(targetAmount);
        vm.prank(bob);
        assertEq(vault.confiscateShares(alice, targetAmount, ""), expected);

        assertEq(vault.balanceOf(alice), assets - expected);
        assertEq(vault.balanceOf(bob), expected);
    }
}
