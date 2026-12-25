// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {Test} from "forge-std-1.17.0/src/Test.sol";
import {IOwnerFreezableV1} from "src/interface/IOwnerFreezableV1.sol";
import {TestOwnerFreezable} from "test/concrete/TestOwnerFreezable.sol";

contract OwnerFreezableOwnerFreezeCheckTransactionTest is Test {
    TestOwnerFreezable internal immutable iOwnerFreezable;

    constructor() {
        iOwnerFreezable = new TestOwnerFreezable();
    }

    function freezeAndList(
        uint256 freezeUntil,
        address from,
        bool fromListed,
        address to,
        bool toListed,
        uint256 protectUntil
    ) internal {
        vm.assume(protectUntil != 0);
        iOwnerFreezable.ownerFreezeUntil(freezeUntil);
        if (fromListed && from != address(0)) {
            iOwnerFreezable.ownerFreezeAlwaysAllowFrom(from, protectUntil);
        }
        if (toListed && to != address(0)) {
            iOwnerFreezable.ownerFreezeAlwaysAllowTo(to, protectUntil);
        }
    }

    function testSupplyChangeAtFreezeBoundaryRevertsWhateverIsListed(
        address party,
        bool burn,
        bool listed,
        uint256 protectUntil,
        uint256 freezeUntil
    ) external {
        address from = burn ? party : address(0);
        address to = burn ? address(0) : party;
        freezeUntil = bound(freezeUntil, block.timestamp, type(uint256).max);
        freezeAndList(freezeUntil, from, listed, to, listed, protectUntil);
        vm.warp(freezeUntil);

        vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, freezeUntil, from, to));
        iOwnerFreezable.exposedOwnerFreezeCheckTransaction(from, to);
    }

    function testRevertsOnlyWhenFrozenAndSupplyChangesOrNeitherPartyListed(
        address from,
        address to,
        bool mint,
        bool burn,
        bool fromListed,
        bool toListed,
        uint256 protectUntil,
        uint256 freezeUntil,
        uint256 time
    ) external {
        if (mint) {
            from = address(0);
        }
        if (burn) {
            to = address(0);
        }
        freezeAndList(freezeUntil, from, fromListed, to, toListed, protectUntil);
        time = bound(time, block.timestamp, type(uint256).max);
        vm.warp(time);

        if (time <= freezeUntil && (from == address(0) || to == address(0) || !(fromListed || toListed))) {
            vm.expectRevert(abi.encodeWithSelector(IOwnerFreezableV1.OwnerFrozen.selector, freezeUntil, from, to));
        }
        iOwnerFreezable.exposedOwnerFreezeCheckTransaction(from, to);
    }
}
