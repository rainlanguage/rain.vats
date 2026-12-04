// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {IUnderlyingAssetV1} from "../../../../src/interface/IUnderlyingAssetV1.sol";
import {
    MalformedUnderlyingTicker,
    MalformedUnderlyingName,
    MalformedUnderlyingIsin
} from "../../../../src/error/ErrUnderlyingAsset.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {OwnableUpgradeable as Ownable} from "@openzeppelin-contracts-upgradeable-5.7.0/access/OwnableUpgradeable.sol";

contract OffchainAssetReceiptVaultSetUnderlyingTest is OffchainAssetReceiptVaultRegistryTest {
    OffchainAssetReceiptVault internal vault;

    function setUp() public override {
        super.setUp();
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
        vault = deployV4(configV4(), 0);
        vm.warp(block.timestamp + 100);
    }

    function assertUnderlying(string memory ticker, string memory name, string memory isin, uint256 timestamp)
        internal
        view
    {
        assertEq(vault.underlyingTicker(), ticker);
        assertEq(vault.underlyingName(), name);
        assertEq(vault.underlyingIsin(), isin);
        assertEq(vault.underlyingTimestamp(), timestamp);
    }

    function testSetUnderlyingSetsAll() external {
        vm.expectEmit(address(vault));
        emit IUnderlyingAssetV1.UnderlyingSet(
            OWNER, "TSLA", "Tesla, Inc.", "US88160R1014", "NVDA", "NVIDIA Corporation", "US67066G1040"
        );
        vm.prank(OWNER);
        vault.setUnderlying("NVDA", "NVIDIA Corporation", "US67066G1040");
        assertUnderlying("NVDA", "NVIDIA Corporation", "US67066G1040", block.timestamp);
    }

    function testSetUnderlyingTickerKeepsNameAndIsin() external {
        vm.expectEmit(address(vault));
        emit IUnderlyingAssetV1.UnderlyingSet(
            OWNER, "TSLA", "Tesla, Inc.", "US88160R1014", "TSLA.X", "Tesla, Inc.", "US88160R1014"
        );
        vm.prank(OWNER);
        vault.setUnderlyingTicker("TSLA.X");
        assertUnderlying("TSLA.X", "Tesla, Inc.", "US88160R1014", block.timestamp);
    }

    function testSetUnderlyingNameKeepsTickerAndIsin() external {
        vm.expectEmit(address(vault));
        emit IUnderlyingAssetV1.UnderlyingSet(
            OWNER, "TSLA", "Tesla, Inc.", "US88160R1014", "TSLA", "Tesla Motors", "US88160R1014"
        );
        vm.prank(OWNER);
        vault.setUnderlyingName("Tesla Motors");
        assertUnderlying("TSLA", "Tesla Motors", "US88160R1014", block.timestamp);
    }

    function testSetUnderlyingIsinKeepsTickerAndName() external {
        vm.expectEmit(address(vault));
        emit IUnderlyingAssetV1.UnderlyingSet(
            OWNER, "TSLA", "Tesla, Inc.", "US88160R1014", "TSLA", "Tesla, Inc.", "US0378331005"
        );
        vm.prank(OWNER);
        vault.setUnderlyingIsin("US0378331005");
        assertUnderlying("TSLA", "Tesla, Inc.", "US0378331005", block.timestamp);
    }

    /// Each set carries the previous set's values as its old values.
    function testSetUnderlyingChainsOldValues() external {
        vm.startPrank(OWNER);
        vault.setUnderlyingTicker("NVDA");
        vm.expectEmit(address(vault));
        emit IUnderlyingAssetV1.UnderlyingSet(
            OWNER, "NVDA", "Tesla, Inc.", "US88160R1014", "NVDA", "NVIDIA Corporation", "US88160R1014"
        );
        vault.setUnderlyingName("NVIDIA Corporation");
        vm.expectEmit(address(vault));
        emit IUnderlyingAssetV1.UnderlyingSet(
            OWNER, "NVDA", "NVIDIA Corporation", "US88160R1014", "NVDA", "NVIDIA Corporation", "US67066G1040"
        );
        vault.setUnderlyingIsin("US67066G1040");
        vm.stopPrank();
        assertUnderlying("NVDA", "NVIDIA Corporation", "US67066G1040", block.timestamp);
    }

    function testSetUnderlyingNotOwner(address caller) external {
        vm.assume(caller != OWNER);
        vm.startPrank(caller);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, caller));
        vault.setUnderlying("NVDA", "NVIDIA Corporation", "US67066G1040");
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, caller));
        vault.setUnderlyingTicker("NVDA");
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, caller));
        vault.setUnderlyingName("NVIDIA Corporation");
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, caller));
        vault.setUnderlyingIsin("US67066G1040");
        vm.stopPrank();
        assertUnderlying("TSLA", "Tesla, Inc.", "US88160R1014", block.timestamp - 100);
    }

    function testSetUnderlyingMalformed() external {
        vm.startPrank(OWNER);
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingTicker.selector, "nvda"));
        vault.setUnderlying("nvda", "NVIDIA Corporation", "US67066G1040");
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingName.selector, "NVIDIA\nCorporation"));
        vault.setUnderlying("NVDA", "NVIDIA\nCorporation", "US67066G1040");
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingIsin.selector, "US67066G1041"));
        vault.setUnderlying("NVDA", "NVIDIA Corporation", "US67066G1041");
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingTicker.selector, ""));
        vault.setUnderlyingTicker("");
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingName.selector, ""));
        vault.setUnderlyingName("");
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingIsin.selector, "XS0000000008"));
        vault.setUnderlyingIsin("XS0000000008");
        vm.stopPrank();
        assertUnderlying("TSLA", "Tesla, Inc.", "US88160R1014", block.timestamp - 100);
    }

    /// With no underlying set, a single field setter reverts on the empty
    /// fields it keeps.
    function testSingleFieldSettersOnUnsetUnderlying() external {
        OffchainAssetReceiptVault v3 = deploy(config(), 0);
        vm.startPrank(OWNER);
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingName.selector, ""));
        v3.setUnderlyingTicker("NVDA");
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingTicker.selector, ""));
        v3.setUnderlyingName("NVIDIA Corporation");
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingTicker.selector, ""));
        v3.setUnderlyingIsin("US67066G1040");
        vm.expectEmit(address(v3));
        emit IUnderlyingAssetV1.UnderlyingSet(OWNER, "", "", "", "NVDA", "NVIDIA Corporation", "US67066G1040");
        v3.setUnderlying("NVDA", "NVIDIA Corporation", "US67066G1040");
        vm.stopPrank();
        assertEq(v3.underlyingTicker(), "NVDA");
        assertEq(v3.underlyingTimestamp(), block.timestamp);
    }
}
