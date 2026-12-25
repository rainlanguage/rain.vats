// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {console2} from "forge-std-1.17.0/src/Test.sol";
import {
    OwnerFreezableOwnerFreezeUntilTest,
    IOwnerFreezableV1
} from "test/abstract/OwnerFreezableOwnerFreezeUntilTest.t.sol";
import {OffchainAssetReceiptVault} from "src/abstract/OffchainAssetReceiptVault.sol";
import {IReceiptV3} from "src/concrete/receipt/Receipt.sol";
import {
    CERTIFY,
    DEPOSIT,
    WITHDRAW,
    CONFISCATE_SHARES,
    CONFISCATE_RECEIPT
} from "src/concrete/authorize/OffchainAssetReceiptVaultAuthorizerV1.sol";
import {IAccessControl} from "@openzeppelin-contracts-5.7.0/access/IAccessControl.sol";

contract OffchainAssetReceiptVaultOwnerFreezeUntilTest is OwnerFreezableOwnerFreezeUntilTest {
    uint256 internal constant CERTIFIED_UNTIL = type(uint128).max;

    enum MintEntrypoint {
        Deposit,
        Mint,
        Redeposit
    }

    enum BurnEntrypoint {
        Withdraw,
        Redeem
    }

    constructor() {
        sAlice = address(123456);
        sBob = address(949330);

        sOwnerFreezable = IOwnerFreezableV1(createVault(sAlice, "vault", "VLT"));
    }

    function setupTokenTransferTest() internal returns (OffchainAssetReceiptVault) {
        vm.startPrank(sAlice);
        OffchainAssetReceiptVault vault = OffchainAssetReceiptVault(payable(address(sOwnerFreezable)));
        IAccessControl(address(vault.authorizer())).grantRole(CERTIFY, sAlice);
        // Certify well past any freeze deadline used in these tests. The
        // freeze tests warp past `frozenUntil` to verify the freeze
        // releases; with inclusive freeze semantics that warp lands at
        // `frozenUntil + 1`, which would also expire a certification set
        // to `block.timestamp + 1`. Set certification far enough out that
        // it stays valid across every warp the tests perform.
        vault.certify(CERTIFIED_UNTIL, false, "");

        IAccessControl(address(vault.authorizer())).grantRole(DEPOSIT, sAlice);
        vault.deposit(1e18, sBob, 0, "");
        vm.stopPrank();
        return vault;
    }

    function giveReasonToTransfer(uint256 seed, address from, address to) internal {
        OffchainAssetReceiptVault vault = OffchainAssetReceiptVault(payable(address(sOwnerFreezable)));
        seed = bound(seed, 0, 2);
        if (seed == 0) {
            console2.log("Giving reason to transfer from:", from);
            vm.prank(sAlice);
            vault.ownerFreezeAlwaysAllowFrom(from, block.timestamp + 1);
            assertEq(vault.ownerFreezeAlwaysAllowedFrom(from), block.timestamp + 1);
        } else if (seed == 1) {
            console2.log("Giving reason to transfer to:", to);
            vm.prank(sAlice);
            vault.ownerFreezeAlwaysAllowTo(to, block.timestamp + 1);
            assertEq(vault.ownerFreezeAlwaysAllowedTo(to), block.timestamp + 1);
        } else {
            console2.log("Giving reason to transfer from:", from, "to:", to);
            uint256 frozenUntil = vault.ownerFrozenUntil();
            // Inclusive boundary: freeze releases at the first block where
            // `block.timestamp > frozenUntil`. Warp past the deadline.
            vm.warp(frozenUntil + 1);
        }
    }

    function testTokenTransferNotFroze() external {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();

        vm.prank(sBob);
        assertTrue(vault.transfer(sAlice, 1e18));
    }

    /// Inclusive boundary: at exactly `block.timestamp == ownerFrozenUntil`
    /// the freeze is still active and transfers revert with `OwnerFrozen`.
    /// `testTokenTransferFroze` only covers `freezeUntil - 1` (strictly
    /// before); without this boundary pin, a regression flipping the
    /// `<=` back to `<` in `ownerFreezeCheckTransaction` would silently
    /// pass the existing tests while breaking the inclusive contract.
    function testTokenTransferFrozenAtExactBoundaryReverts() external {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();

        uint256 freezeUntil = block.timestamp + 1;
        vm.prank(sAlice);
        vault.ownerFreezeUntil(freezeUntil);

        vm.warp(freezeUntil);
        vm.prank(sBob);
        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, freezeUntil, sBob, sAlice));
        assertFalse(vault.transfer(sAlice, 1e18));
    }

    /// Inclusive boundary, post-release side: at exactly `block.timestamp
    /// == ownerFrozenUntil + 1` the freeze releases and a transfer with
    /// no allow-list entries succeeds. Pinned alongside the boundary-
    /// revert test so a regression that shifted the inclusivity in either
    /// direction trips one of the two.
    function testTokenTransferUnfrozenJustAfterBoundary() external {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();

        uint256 freezeUntil = block.timestamp + 1;
        vm.prank(sAlice);
        vault.ownerFreezeUntil(freezeUntil);

        vm.warp(freezeUntil + 1);
        vm.prank(sBob);
        assertTrue(vault.transfer(sAlice, 1e18));
    }

    function testTokenTransferFroze(uint256 seed) external {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();

        uint256 freezeUntil = block.timestamp + 1;
        vm.prank(sAlice);
        vault.ownerFreezeUntil(freezeUntil);

        // Cannot transfer while frozen.
        vm.prank(sBob);
        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, freezeUntil, sBob, sAlice));
        assertFalse(vault.transfer(sAlice, 1e18));

        // Can transfer again if there's a reason to allow it.
        giveReasonToTransfer(seed, sBob, sAlice);
        vm.prank(sBob);
        assertTrue(vault.transfer(sAlice, 1e18));

        // Alice can't transfer while everything is frozen.
        vm.warp(freezeUntil - 1);
        vm.prank(sAlice);
        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, freezeUntil, sAlice, sBob));
        assertFalse(vault.transfer(sBob, 1e18));
    }

    function testReceiptTransferFroze(uint256 seed) external {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();

        IReceiptV3 receipt = vault.receipt();

        uint256 freezeUntil = block.timestamp + 1;
        vm.prank(sAlice);
        vault.ownerFreezeUntil(freezeUntil);

        // Cannot transfer while frozen.
        vm.startPrank(sBob);

        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, freezeUntil, sBob, sAlice));
        receipt.safeTransferFrom(sBob, sAlice, 1, 1e18, "");
        vm.stopPrank();

        // Can transfer again if there's a reason to allow it.
        giveReasonToTransfer(seed, sBob, sAlice);
        vm.startPrank(sBob);
        receipt.safeTransferFrom(sBob, sAlice, 1, 1e18, "");
        vm.stopPrank();

        // Alice can't transfer while everything is frozen.
        vm.warp(freezeUntil - 1);
        vm.prank(sAlice);
        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, freezeUntil, sAlice, sBob));
        receipt.safeTransferFrom(sAlice, sBob, 1, 1e18, "");
        vm.stopPrank();
    }

    function alwaysAllow(OffchainAssetReceiptVault vault, bool listFrom, address from, bool listTo, address to)
        internal
    {
        vm.startPrank(sAlice);
        if (listFrom) {
            vault.ownerFreezeAlwaysAllowFrom(from, block.timestamp);
        }
        if (listTo) {
            vault.ownerFreezeAlwaysAllowTo(to, block.timestamp);
        }
        vm.stopPrank();
        assertEq(vault.ownerFreezeAlwaysAllowedFrom(from), listFrom ? block.timestamp : 0);
        assertEq(vault.ownerFreezeAlwaysAllowedTo(to), listTo ? block.timestamp : 0);
    }

    function freezeThenWarp(OffchainAssetReceiptVault vault, uint256 freezeUntil, uint256 time) internal {
        vm.prank(sAlice);
        vault.ownerFreezeUntil(freezeUntil);
        assertEq(vault.ownerFrozenUntil(), freezeUntil);
        vm.warp(time);
    }

    function setupDuringFreeze(uint256 freezeUntil, uint256 time)
        internal
        returns (OffchainAssetReceiptVault, uint256)
    {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();
        freezeUntil = bound(freezeUntil, block.timestamp + 1, type(uint256).max);
        freezeThenWarp(vault, freezeUntil, bound(time, block.timestamp, freezeUntil - 1));
        return (vault, freezeUntil);
    }

    function setupAtFreezeBoundary(uint256 freezeUntil) internal returns (OffchainAssetReceiptVault, uint256) {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();
        freezeUntil = bound(freezeUntil, block.timestamp, type(uint256).max);
        freezeThenWarp(vault, freezeUntil, freezeUntil);
        return (vault, freezeUntil);
    }

    function setupAfterFreeze(uint256 freezeUntil, uint256 time) internal returns (OffchainAssetReceiptVault) {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();
        freezeUntil = bound(freezeUntil, block.timestamp, CERTIFIED_UNTIL - 1);
        freezeThenWarp(vault, freezeUntil, bound(time, freezeUntil + 1, CERTIFIED_UNTIL));
        return vault;
    }

    function mintCalldata(OffchainAssetReceiptVault vault, MintEntrypoint entrypoint, uint256 amount)
        internal
        view
        returns (bytes memory)
    {
        if (entrypoint == MintEntrypoint.Deposit) {
            return abi.encodeCall(vault.deposit, (amount, sBob, 0, ""));
        }
        if (entrypoint == MintEntrypoint.Mint) {
            return abi.encodeCall(vault.mint, (amount, sBob, 0, ""));
        }
        return abi.encodeCall(vault.redeposit, (amount, sBob, vault.highwaterId(), ""));
    }

    function checkFrozenMintRefused(
        OffchainAssetReceiptVault vault,
        address caller,
        bytes memory mint,
        uint256 freezeUntil,
        bool zeroIsAlwaysAllowedFrom,
        bool receiverIsAlwaysAllowedTo
    ) internal {
        uint256 snapshot = vm.snapshotState();
        alwaysAllow(vault, zeroIsAlwaysAllowedFrom, address(0), receiverIsAlwaysAllowedTo, sBob);
        vm.prank(caller);
        (bool success, bytes memory returned) = address(vault).call(mint);
        assertFalse(success);
        assertEq(
            returned, abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, freezeUntil, address(0), sBob)
        );
        assertTrue(vm.revertToState(snapshot));
    }

    function checkFrozenMintRefusedInEveryListState(
        OffchainAssetReceiptVault vault,
        address caller,
        bytes memory mint,
        uint256 freezeUntil
    ) internal {
        checkFrozenMintRefused(vault, caller, mint, freezeUntil, false, false);
        checkFrozenMintRefused(vault, caller, mint, freezeUntil, true, false);
        checkFrozenMintRefused(vault, caller, mint, freezeUntil, false, true);
        checkFrozenMintRefused(vault, caller, mint, freezeUntil, true, true);
    }

    function checkMintRefusedInEveryListState(
        OffchainAssetReceiptVault vault,
        MintEntrypoint entrypoint,
        uint256 freezeUntil
    ) internal {
        checkFrozenMintRefusedInEveryListState(
            vault, sAlice, mintCalldata(vault, entrypoint, vault.balanceOf(sBob)), freezeUntil
        );
    }

    function checkMintPasses(
        OffchainAssetReceiptVault vault,
        MintEntrypoint entrypoint,
        bool zeroIsAlwaysAllowedFrom,
        bool receiverIsAlwaysAllowedTo
    ) internal {
        uint256 snapshot = vm.snapshotState();
        alwaysAllow(vault, zeroIsAlwaysAllowedFrom, address(0), receiverIsAlwaysAllowedTo, sBob);
        uint256 amount = vault.balanceOf(sBob);
        uint256 supply = vault.totalSupply();
        bytes memory mint = mintCalldata(vault, entrypoint, amount);
        vm.prank(sAlice);
        (bool success,) = address(vault).call(mint);
        assertTrue(success);
        assertEq(vault.balanceOf(sBob), amount + amount);
        assertEq(vault.totalSupply(), supply + amount);
        assertTrue(vm.revertToState(snapshot));
    }

    function checkMintPassesInEveryListState(OffchainAssetReceiptVault vault, MintEntrypoint entrypoint) internal {
        checkMintPasses(vault, entrypoint, false, false);
        checkMintPasses(vault, entrypoint, true, false);
        checkMintPasses(vault, entrypoint, false, true);
        checkMintPasses(vault, entrypoint, true, true);
    }

    function testDepositRevertsDuringFreezeInEveryListState(uint256 freezeUntil, uint256 time) external {
        (OffchainAssetReceiptVault vault, uint256 frozenUntil) = setupDuringFreeze(freezeUntil, time);
        checkMintRefusedInEveryListState(vault, MintEntrypoint.Deposit, frozenUntil);
    }

    function testMintRevertsDuringFreezeInEveryListState(uint256 freezeUntil, uint256 time) external {
        (OffchainAssetReceiptVault vault, uint256 frozenUntil) = setupDuringFreeze(freezeUntil, time);
        checkMintRefusedInEveryListState(vault, MintEntrypoint.Mint, frozenUntil);
    }

    function testRedepositRevertsDuringFreezeInEveryListState(uint256 freezeUntil, uint256 time) external {
        (OffchainAssetReceiptVault vault, uint256 frozenUntil) = setupDuringFreeze(freezeUntil, time);
        checkMintRefusedInEveryListState(vault, MintEntrypoint.Redeposit, frozenUntil);
    }

    function testDepositRevertsAtFreezeBoundaryInEveryListState(uint256 freezeUntil) external {
        (OffchainAssetReceiptVault vault, uint256 frozenUntil) = setupAtFreezeBoundary(freezeUntil);
        checkMintRefusedInEveryListState(vault, MintEntrypoint.Deposit, frozenUntil);
    }

    function testMintRevertsAtFreezeBoundaryInEveryListState(uint256 freezeUntil) external {
        (OffchainAssetReceiptVault vault, uint256 frozenUntil) = setupAtFreezeBoundary(freezeUntil);
        checkMintRefusedInEveryListState(vault, MintEntrypoint.Mint, frozenUntil);
    }

    function testRedepositRevertsAtFreezeBoundaryInEveryListState(uint256 freezeUntil) external {
        (OffchainAssetReceiptVault vault, uint256 frozenUntil) = setupAtFreezeBoundary(freezeUntil);
        checkMintRefusedInEveryListState(vault, MintEntrypoint.Redeposit, frozenUntil);
    }

    function testDepositPassesAfterFreezeInEveryListState(uint256 freezeUntil, uint256 time) external {
        checkMintPassesInEveryListState(setupAfterFreeze(freezeUntil, time), MintEntrypoint.Deposit);
    }

    function testMintPassesAfterFreezeInEveryListState(uint256 freezeUntil, uint256 time) external {
        checkMintPassesInEveryListState(setupAfterFreeze(freezeUntil, time), MintEntrypoint.Mint);
    }

    function testRedepositPassesAfterFreezeInEveryListState(uint256 freezeUntil, uint256 time) external {
        checkMintPassesInEveryListState(setupAfterFreeze(freezeUntil, time), MintEntrypoint.Redeposit);
    }

    function setupFrozenAndCertified(uint256 freezeUntil, uint256 time)
        internal
        returns (OffchainAssetReceiptVault, uint256)
    {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();
        freezeUntil = bound(freezeUntil, block.timestamp, CERTIFIED_UNTIL);
        freezeThenWarp(vault, freezeUntil, bound(time, block.timestamp, freezeUntil));
        return (vault, freezeUntil);
    }

    function checkShareTransferPassesDuringFreeze(uint256 freezeUntil, uint256 time, bool listFrom, bool listTo)
        internal
    {
        (OffchainAssetReceiptVault vault, uint256 frozenUntil) = setupFrozenAndCertified(freezeUntil, time);
        uint256 amount = vault.balanceOf(sBob);

        vm.prank(sBob);
        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, frozenUntil, sBob, sAlice));
        assertFalse(vault.transfer(sAlice, amount));

        alwaysAllow(vault, listFrom, sBob, listTo, sAlice);
        assertLe(block.timestamp, vault.ownerFrozenUntil());
        vm.prank(sBob);
        assertTrue(vault.transfer(sAlice, amount));
        assertEq(vault.balanceOf(sBob), 0);
        assertEq(vault.balanceOf(sAlice), amount);
    }

    function checkReceiptTransferPassesDuringFreeze(uint256 freezeUntil, uint256 time, bool listFrom, bool listTo)
        internal
    {
        (OffchainAssetReceiptVault vault, uint256 frozenUntil) = setupFrozenAndCertified(freezeUntil, time);
        IReceiptV3 receipt = vault.receipt();
        uint256 id = vault.highwaterId();
        uint256 amount = receipt.balanceOf(sBob, id);

        vm.prank(sBob);
        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, frozenUntil, sBob, sAlice));
        receipt.safeTransferFrom(sBob, sAlice, id, amount, "");

        alwaysAllow(vault, listFrom, sBob, listTo, sAlice);
        assertLe(block.timestamp, vault.ownerFrozenUntil());
        vm.prank(sBob);
        receipt.safeTransferFrom(sBob, sAlice, id, amount, "");
        assertEq(receipt.balanceOf(sBob, id), 0);
        assertEq(receipt.balanceOf(sAlice, id), amount);
    }

    function burn(OffchainAssetReceiptVault vault, BurnEntrypoint entrypoint, uint256 amount, uint256 id) internal {
        vm.prank(sBob);
        if (entrypoint == BurnEntrypoint.Withdraw) {
            vault.withdraw(amount, sBob, sBob, id, "");
        } else {
            vault.redeem(amount, sBob, sBob, id, "");
        }
    }

    function checkBurnPassesDuringFreeze(
        BurnEntrypoint entrypoint,
        uint256 freezeUntil,
        uint256 time,
        bool listBurner,
        bool listZero
    ) internal {
        (OffchainAssetReceiptVault vault, uint256 frozenUntil) = setupFrozenAndCertified(freezeUntil, time);
        vm.startPrank(sAlice);
        IAccessControl(address(vault.authorizer())).grantRole(WITHDRAW, sBob);
        vm.stopPrank();
        uint256 id = vault.highwaterId();
        uint256 amount = vault.balanceOf(sBob);
        uint256 supply = vault.totalSupply();

        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, frozenUntil, sBob, address(0)));
        burn(vault, entrypoint, amount, id);

        alwaysAllow(vault, listBurner, sBob, listZero, address(0));
        assertLe(block.timestamp, vault.ownerFrozenUntil());
        burn(vault, entrypoint, amount, id);
        assertEq(vault.balanceOf(sBob), 0);
        assertEq(vault.totalSupply(), supply - amount);
        assertEq(vault.receipt().balanceOf(sBob, id), 0);
    }

    function testShareTransferPassesDuringFreezeWhenSenderIsAlwaysAllowedFrom(uint256 freezeUntil, uint256 time)
        external
    {
        checkShareTransferPassesDuringFreeze(freezeUntil, time, true, false);
    }

    function testShareTransferPassesDuringFreezeWhenRecipientIsAlwaysAllowedTo(uint256 freezeUntil, uint256 time)
        external
    {
        checkShareTransferPassesDuringFreeze(freezeUntil, time, false, true);
    }

    function testReceiptTransferPassesDuringFreezeWhenSenderIsAlwaysAllowedFrom(uint256 freezeUntil, uint256 time)
        external
    {
        checkReceiptTransferPassesDuringFreeze(freezeUntil, time, true, false);
    }

    function testReceiptTransferPassesDuringFreezeWhenRecipientIsAlwaysAllowedTo(uint256 freezeUntil, uint256 time)
        external
    {
        checkReceiptTransferPassesDuringFreeze(freezeUntil, time, false, true);
    }

    function testWithdrawPassesDuringFreezeWhenBurnerIsAlwaysAllowedFrom(uint256 freezeUntil, uint256 time) external {
        checkBurnPassesDuringFreeze(BurnEntrypoint.Withdraw, freezeUntil, time, true, false);
    }

    function testWithdrawPassesDuringFreezeWhenZeroIsAlwaysAllowedTo(uint256 freezeUntil, uint256 time) external {
        checkBurnPassesDuringFreeze(BurnEntrypoint.Withdraw, freezeUntil, time, false, true);
    }

    function testRedeemPassesDuringFreezeWhenBurnerIsAlwaysAllowedFrom(uint256 freezeUntil, uint256 time) external {
        checkBurnPassesDuringFreeze(BurnEntrypoint.Redeem, freezeUntil, time, true, false);
    }

    function testRedeemPassesDuringFreezeWhenZeroIsAlwaysAllowedTo(uint256 freezeUntil, uint256 time) external {
        checkBurnPassesDuringFreeze(BurnEntrypoint.Redeem, freezeUntil, time, false, true);
    }

    function receiptMintAuthorization(OffchainAssetReceiptVault vault) internal view returns (bytes memory) {
        uint256[] memory ids = new uint256[](1);
        ids[0] = vault.highwaterId();
        uint256[] memory amounts = new uint256[](1);
        amounts[0] = vault.balanceOf(sBob);
        return abi.encodeCall(vault.authorizeReceiptTransfer3, (sAlice, address(0), sBob, ids, amounts));
    }

    function testReceiptMintAuthorizationRevertsDuringFreezeInEveryListState(uint256 freezeUntil, uint256 time)
        external
    {
        (OffchainAssetReceiptVault vault, uint256 frozenUntil) = setupDuringFreeze(freezeUntil, time);
        checkFrozenMintRefusedInEveryListState(
            vault, address(vault.receipt()), receiptMintAuthorization(vault), frozenUntil
        );
    }

    function testReceiptMintAuthorizationRevertsAtFreezeBoundaryInEveryListState(uint256 freezeUntil) external {
        (OffchainAssetReceiptVault vault, uint256 frozenUntil) = setupAtFreezeBoundary(freezeUntil);
        checkFrozenMintRefusedInEveryListState(
            vault, address(vault.receipt()), receiptMintAuthorization(vault), frozenUntil
        );
    }

    function checkReceiptMintAuthorizationPasses(
        OffchainAssetReceiptVault vault,
        bool zeroIsAlwaysAllowedFrom,
        bool receiverIsAlwaysAllowedTo
    ) internal {
        uint256 snapshot = vm.snapshotState();
        alwaysAllow(vault, zeroIsAlwaysAllowedFrom, address(0), receiverIsAlwaysAllowedTo, sBob);
        bytes memory authorization = receiptMintAuthorization(vault);
        vm.prank(address(vault.receipt()));
        (bool success,) = address(vault).call(authorization);
        assertTrue(success);
        assertTrue(vm.revertToState(snapshot));
    }

    function testReceiptMintAuthorizationPassesAfterFreezeInEveryListState(uint256 freezeUntil, uint256 time) external {
        OffchainAssetReceiptVault vault = setupAfterFreeze(freezeUntil, time);
        checkReceiptMintAuthorizationPasses(vault, false, false);
        checkReceiptMintAuthorizationPasses(vault, true, false);
        checkReceiptMintAuthorizationPasses(vault, false, true);
        checkReceiptMintAuthorizationPasses(vault, true, true);
    }

    function testTokenWithdrawFrozen(uint256 seed) external {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();
        vm.startPrank(sAlice);
        IAccessControl(address(vault.authorizer())).grantRole(WITHDRAW, sBob);

        uint256 freezeUntil = block.timestamp + 1;
        vault.ownerFreezeUntil(freezeUntil);
        vm.stopPrank();

        // Bob can't withdraw to himself while frozen.
        vm.prank(sBob);
        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, freezeUntil, sBob, address(0)));
        vault.withdraw(1e18, sBob, sBob, 1, "");
        // But if there's a reason to allow it, he can.
        giveReasonToTransfer(seed, sBob, address(0));
        vm.prank(sBob);
        vault.withdraw(1e18, sBob, sBob, 1, "");
    }

    function testTokenRedeemFrozen(uint256 seed) external {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();
        vm.startPrank(sAlice);
        IAccessControl(address(vault.authorizer())).grantRole(WITHDRAW, sBob);

        uint256 freezeUntil = block.timestamp + 1;
        vault.ownerFreezeUntil(freezeUntil);
        vm.stopPrank();

        // Bob can't withdraw to himself while frozen.
        vm.prank(sBob);
        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, freezeUntil, sBob, address(0)));
        vault.redeem(1e18, sBob, sBob, 1, "");
        // But if there's a reason to allow it, he can.
        giveReasonToTransfer(seed, sBob, address(0));
        vm.prank(sBob);
        vault.redeem(1e18, sBob, sBob, 1, "");
    }

    function testTokenConfiscateFrozen(uint256 seed) external {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();
        vm.startPrank(sAlice);
        IAccessControl(address(vault.authorizer())).grantRole(CONFISCATE_SHARES, sAlice);

        uint256 freezeUntil = block.timestamp + 1;
        vault.ownerFreezeUntil(freezeUntil);
        vm.stopPrank();

        // Alice can't confiscate from Bob while frozen.
        vm.prank(sAlice);
        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, freezeUntil, sBob, sAlice));
        vault.confiscateShares(sBob, 1e18, "");

        giveReasonToTransfer(seed, sBob, sAlice);
        vm.prank(sAlice);
        vault.confiscateShares(sBob, 1e18, "");
    }

    function testReceiptConfiscateFrozen(uint256 seed) external {
        OffchainAssetReceiptVault vault = setupTokenTransferTest();
        vm.startPrank(sAlice);
        IAccessControl(address(vault.authorizer())).grantRole(CONFISCATE_RECEIPT, sAlice);

        uint256 freezeUntil = block.timestamp + 1;
        vault.ownerFreezeUntil(freezeUntil);
        vm.stopPrank();

        // Alice can't confiscate from Bob while frozen.
        vm.prank(sAlice);
        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, freezeUntil, sBob, sAlice));
        vault.confiscateReceipt(sBob, 1, 1e18, "");

        giveReasonToTransfer(seed, sBob, sAlice);
        vm.prank(sAlice);
        vault.confiscateReceipt(sBob, 1, 1e18, "");
    }
}
