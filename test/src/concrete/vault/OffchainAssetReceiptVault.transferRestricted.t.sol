// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVaultTest, Vm} from "test/abstract/OffchainAssetReceiptVaultTest.sol";
import {OffchainAssetReceiptVault, DEPOSIT, WITHDRAW, CERTIFY} from "src/abstract/OffchainAssetReceiptVault.sol";
import {Receipt as ReceiptContract} from "src/concrete/receipt/Receipt.sol";
import {
    OffchainAssetReceiptVaultAuthorizerV1,
    TransferRestricted,
    CertificationExpired
} from "src/concrete/authorize/OffchainAssetReceiptVaultAuthorizerV1.sol";
import {LibUniqueAddressesGenerator} from "../../../lib/LibUniqueAddressesGenerator.sol";

contract OffchainAssetReceiptVaultTransferRestrictedTest is OffchainAssetReceiptVaultTest {
    /// `alice` administers and holds `DEPOSIT` and `CERTIFY`, certifies until
    /// 2000 and mints `assets` of shares and receipt id 1 to `bob`. Expiry
    /// warps past the certification.
    function setUpVault(address alice, address bob, uint256 assets, bool isCertificationExpired)
        internal
        returns (OffchainAssetReceiptVault vault, ReceiptContract receipt)
    {
        vm.warp(1000);
        vm.recordLogs();
        vault = createVault(alice, "Offchain", "OFF");
        Vm.Log[] memory logs = vm.getRecordedLogs();
        receipt = getReceipt(logs);

        OffchainAssetReceiptVaultAuthorizerV1 authorizer =
            OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer()));
        vm.startPrank(alice);
        authorizer.grantRole(DEPOSIT, alice);
        authorizer.grantRole(CERTIFY, alice);
        vault.certify(2000, false, "");
        vault.deposit(assets, bob, 0, "");
        vm.stopPrank();

        if (isCertificationExpired) {
            vm.warp(3000);
        }
        assertEq(vault.isCertificationExpired(), isCertificationExpired);
    }

    function unrestrict(OffchainAssetReceiptVault vault, address admin, address account) internal {
        OffchainAssetReceiptVaultAuthorizerV1 authorizer =
            OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer()));
        vm.prank(admin);
        authorizer.setTransferRestricted(account, false);
    }

    function testRestrictedSenderCannotTransfer(
        uint256 aliceSeed,
        uint256 bobSeed,
        uint256 carolSeed,
        uint256 assets,
        uint256 amount,
        bool isCertificationExpired
    ) external {
        (address alice, address bob, address carol) =
            LibUniqueAddressesGenerator.generateUniqueAddresses(vm, aliceSeed, bobSeed, carolSeed);
        assets = bound(assets, 1, type(uint128).max);
        amount = bound(amount, 1, assets);
        (OffchainAssetReceiptVault vault, ReceiptContract receipt) =
            setUpVault(alice, bob, assets, isCertificationExpired);

        restrictTransfer(vault, alice, bob);
        checkTransfersRestricted(vault, receipt, bob, carol, amount);

        unrestrict(vault, alice, bob);
        checkTransfersRestored(vault, receipt, bob, carol, amount, isCertificationExpired);
    }

    function testRestrictedReceiverCannotReceive(
        uint256 aliceSeed,
        uint256 bobSeed,
        uint256 carolSeed,
        uint256 assets,
        uint256 amount,
        bool isCertificationExpired
    ) external {
        (address alice, address bob, address carol) =
            LibUniqueAddressesGenerator.generateUniqueAddresses(vm, aliceSeed, bobSeed, carolSeed);
        assets = bound(assets, 1, type(uint128).max);
        amount = bound(amount, 1, assets);
        (OffchainAssetReceiptVault vault, ReceiptContract receipt) =
            setUpVault(alice, bob, assets, isCertificationExpired);

        restrictTransfer(vault, alice, carol);
        checkTransfersRestricted(vault, receipt, bob, carol, amount);

        unrestrict(vault, alice, carol);
        checkTransfersRestored(vault, receipt, bob, carol, amount, isCertificationExpired);
    }

    function checkTransfersRestricted(
        OffchainAssetReceiptVault vault,
        ReceiptContract receipt,
        address from,
        address to,
        uint256 amount
    ) internal {
        uint256 shares = vault.balanceOf(from);
        uint256 receipts = receipt.balanceOf(from, 1);

        vm.startPrank(from);
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, from, to));
        // The call is asserted to revert, so has no return value to check.
        // forge-lint: disable-next-line(erc20-unchecked-transfer)
        vault.transfer(to, amount);
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, from, to));
        receipt.safeTransferFrom(from, to, 1, amount, "");
        vm.stopPrank();

        assertEq(vault.balanceOf(from), shares);
        assertEq(receipt.balanceOf(from, 1), receipts);
    }

    function checkTransfersRestored(
        OffchainAssetReceiptVault vault,
        ReceiptContract receipt,
        address from,
        address to,
        uint256 amount,
        bool isCertificationExpired
    ) internal {
        vm.startPrank(from);
        if (isCertificationExpired) {
            vm.expectRevert(abi.encodeWithSelector(CertificationExpired.selector, from, to));
            // forge-lint: disable-next-line(erc20-unchecked-transfer)
            vault.transfer(to, amount);
            vm.expectRevert(abi.encodeWithSelector(CertificationExpired.selector, from, to));
            receipt.safeTransferFrom(from, to, 1, amount, "");
        } else {
            assertTrue(vault.transfer(to, amount));
            receipt.safeTransferFrom(from, to, 1, amount, "");
            assertEq(vault.balanceOf(to), amount);
            assertEq(receipt.balanceOf(to, 1), amount);
        }
        vm.stopPrank();
    }

    /// A `DEPOSIT` holder cannot mint to a restricted account that lacks the
    /// role.
    function testRestrictedReceiverCannotBeMintedTo(
        uint256 aliceSeed,
        uint256 bobSeed,
        uint256 carolSeed,
        uint256 assets,
        bool isCertificationExpired
    ) external {
        (address alice, address bob, address carol) =
            LibUniqueAddressesGenerator.generateUniqueAddresses(vm, aliceSeed, bobSeed, carolSeed);
        assets = bound(assets, 1, type(uint128).max);
        (OffchainAssetReceiptVault vault,) = setUpVault(alice, bob, assets, isCertificationExpired);

        restrictTransfer(vault, alice, carol);

        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, address(0), carol));
        vault.deposit(assets, carol, 0, "");
    }

    /// A restricted `DEPOSIT` holder can mint to itself and a restricted
    /// `WITHDRAW` holder can burn its own shares and receipts.
    function testRestrictedMintBurnExempt(
        uint256 aliceSeed,
        uint256 bobSeed,
        uint256 assets,
        uint256 burn,
        bool isCertificationExpired
    ) external {
        (address alice, address bob) = LibUniqueAddressesGenerator.generateUniqueAddresses(vm, aliceSeed, bobSeed);
        assets = bound(assets, 1, type(uint128).max);
        burn = bound(burn, 1, assets);
        (OffchainAssetReceiptVault vault, ReceiptContract receipt) =
            setUpVault(alice, bob, assets, isCertificationExpired);

        restrictTransfer(vault, alice, alice);

        vm.startPrank(alice);
        OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer())).grantRole(WITHDRAW, alice);
        vault.deposit(assets, alice, 0, "");
        assertEq(vault.balanceOf(alice), assets);
        assertEq(receipt.balanceOf(alice, 2), assets);

        vault.redeem(burn, alice, alice, 2, "");
        vm.stopPrank();

        assertEq(vault.balanceOf(alice), assets - burn);
        assertEq(receipt.balanceOf(alice, 2), assets - burn);
    }
}
