// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {Vm} from "forge-std-1.17.0/src/Test.sol";
import {OwnableUpgradeable} from "@openzeppelin-contracts-upgradeable-5.7.0/access/OwnableUpgradeable.sol";
import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {IUnderlyingV2} from "../../../../src/interface/IUnderlyingV2.sol";
import {IAssetIdV1} from "../../../../src/interface/IAssetIdV1.sol";
import {AssetId} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {
    MalformedUnderlyingTicker,
    MalformedUnderlyingName,
    MalformedUnderlyingAssetId
} from "../../../../src/error/ErrUnderlying.sol";
import {UNDERLYING_STORAGE_LOCATION} from "../../../../src/lib/LibSecurity.sol";
import {ERC20_STORAGE_LOCATION} from "../../../../src/lib/LibERC20Storage.sol";
import {TOKEN_CONFIG_STORAGE_LOCATION} from "../../../../src/lib/LibTokenConfig.sol";
import {UnderlyingSetForwarder} from "../../../concrete/UnderlyingSetForwarder.sol";

/// `IUnderlyingV2.setUnderlying` on a vault initialized without a listing, so
/// every set value is an override that applies.
contract OffchainAssetReceiptVaultUnderlyingTest is OffchainAssetReceiptVaultRegistryTest {
    string internal constant NVDA_ISIN = "US67066G1040";
    string internal constant META_ISIN = "US30303M1027";

    OffchainAssetReceiptVault internal sVault;

    function setUp() public override {
        super.setUp();
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
        sVault = deploy(config(), 0);
    }

    function emptyAssetId() internal pure returns (AssetId memory) {
        return AssetId({kind: bytes32(0), id: ""});
    }

    function underlying() internal view returns (IUnderlyingV2) {
        return IUnderlyingV2(address(sVault));
    }

    function testStorageLocation() external pure {
        assertEq(
            UNDERLYING_STORAGE_LOCATION,
            keccak256(abi.encode(uint256(keccak256("rain.storage.underlying.1")) - 1)) & ~bytes32(uint256(0xff))
        );
        assertEq(UNDERLYING_STORAGE_LOCATION, 0xc5c1ed5563e8e77e516055b037edac16f1d2acbaba4a5d944a7dc6677225a100);
    }

    /// The struct is append-only behind a beacon, so the field offsets are positional.
    function testStorageLayoutPin() external {
        vm.warp(1_800_000_000);
        vm.prank(OWNER);
        underlying().setUnderlying("NVDA", "NVIDIA", isin(NVDA_ISIN));
        assertEq(
            vm.load(address(sVault), UNDERLYING_STORAGE_LOCATION),
            bytes32(0x4e56444100000000000000000000000000000000000000000000000000000008)
        );
        assertEq(
            vm.load(address(sVault), bytes32(uint256(UNDERLYING_STORAGE_LOCATION) + 1)),
            bytes32(0x4e5649444941000000000000000000000000000000000000000000000000000c)
        );
        assertEq(vm.load(address(sVault), bytes32(uint256(UNDERLYING_STORAGE_LOCATION) + 2)), ISIN_KIND);
        assertEq(
            vm.load(address(sVault), bytes32(uint256(UNDERLYING_STORAGE_LOCATION) + 3)),
            bytes32(0x5553363730363647313034300000000000000000000000000000000000000018)
        );
        assertEq(
            vm.load(address(sVault), bytes32(uint256(UNDERLYING_STORAGE_LOCATION) + 4)), bytes32(uint256(1_800_000_000))
        );
    }

    function testSetUnderlyingStampsBlockTimestamp(uint32 timestamp) external {
        vm.assume(timestamp > 0);
        vm.warp(timestamp);
        vm.prank(OWNER);
        underlying().setUnderlying("NVDA", "NVIDIA Corporation", isin(NVDA_ISIN));
        assertEq(
            vm.load(address(sVault), bytes32(uint256(UNDERLYING_STORAGE_LOCATION) + 4)), bytes32(uint256(timestamp))
        );
    }

    function testSetUnderlyingLeavesOzErc20SlotsUntouched() external {
        bytes32 nameSlot = vm.load(address(sVault), bytes32(uint256(ERC20_STORAGE_LOCATION) + 3));
        bytes32 symbolSlot = vm.load(address(sVault), bytes32(uint256(ERC20_STORAGE_LOCATION) + 4));
        vm.prank(OWNER);
        underlying().setUnderlying("NVDA", "NVIDIA", isin(NVDA_ISIN));
        assertEq(vm.load(address(sVault), bytes32(uint256(ERC20_STORAGE_LOCATION) + 3)), nameSlot);
        assertEq(vm.load(address(sVault), bytes32(uint256(ERC20_STORAGE_LOCATION) + 4)), symbolSlot);
    }

    /// Only the timestamp marks an override as set.
    function testUnderlyingValuesWithoutTimestampAreNotAnOverride() external {
        vm.store(
            address(sVault),
            UNDERLYING_STORAGE_LOCATION,
            bytes32(0x4e56444100000000000000000000000000000000000000000000000000000008)
        );
        vm.store(
            address(sVault),
            bytes32(uint256(UNDERLYING_STORAGE_LOCATION) + 1),
            bytes32(0x4e5649444941000000000000000000000000000000000000000000000000000c)
        );
        assertEq(underlying().underlyingTicker(), "");
        assertEq(underlying().underlyingName(), "");
    }

    /// With no override, `underlyingTicker()` is the listing ticker the vault
    /// was initialized with.
    function testUnsetTickerFallsBackToListingTicker() external {
        // `listingTicker` follows the two-slot `AssetId`: "NVDA" as a short string.
        vm.store(
            address(sVault),
            bytes32(uint256(TOKEN_CONFIG_STORAGE_LOCATION) + 2),
            bytes32(0x4e56444100000000000000000000000000000000000000000000000000000008)
        );
        assertEq(underlying().underlyingTicker(), "NVDA");
    }

    function testGettersUnset() external view {
        assertEq(underlying().underlyingTicker(), "");
        assertEq(underlying().underlyingName(), "");
        assertAssetIdEq(IAssetIdV1(address(sVault)).assetId(), emptyAssetId(), "assetId");
    }

    function testSetUnderlyingStoresValues() external {
        vm.prank(OWNER);
        underlying().setUnderlying("NVDA", "NVIDIA Corporation", isin(NVDA_ISIN));
        assertEq(underlying().underlyingTicker(), "NVDA");
        assertEq(underlying().underlyingName(), "NVIDIA Corporation");
        assertAssetIdEq(IAssetIdV1(address(sVault)).assetId(), isin(NVDA_ISIN), "assetId");
    }

    function testSetUnderlyingEmitsEvent() external {
        vm.expectEmit(address(sVault));
        emit IUnderlyingV2.UnderlyingSet(OWNER, "", "", emptyAssetId(), "NVDA", "NVIDIA Corporation", isin(NVDA_ISIN));
        vm.prank(OWNER);
        underlying().setUnderlying("NVDA", "NVIDIA Corporation", isin(NVDA_ISIN));
    }

    /// Checked against the raw log, not the interface's own declaration.
    function testUnderlyingSetIndexesSender() external {
        vm.recordLogs();
        vm.prank(OWNER);
        underlying().setUnderlying("NVDA", "NVIDIA Corporation", isin(NVDA_ISIN));
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(logs.length, 1);
        assertEq(logs[0].emitter, address(sVault));
        assertEq(logs[0].topics.length, 2);
        assertEq(
            logs[0].topics[0],
            keccak256("UnderlyingSet(address,string,string,(bytes32,string),string,string,(bytes32,string))")
        );
        assertEq(logs[0].topics[1], bytes32(uint256(uint160(OWNER))));
        assertEq(logs[0].data, abi.encode("", "", emptyAssetId(), "NVDA", "NVIDIA Corporation", isin(NVDA_ISIN)));
    }

    function testSetUnderlyingOverwrites() external {
        vm.warp(100);
        vm.prank(OWNER);
        underlying().setUnderlying("FB", "Meta Platforms, Inc.", isin(META_ISIN));

        vm.warp(200);
        vm.expectEmit(address(sVault));
        emit IUnderlyingV2.UnderlyingSet(
            OWNER, "FB", "Meta Platforms, Inc.", isin(META_ISIN), "META", "Meta Platforms Inc", isin(NVDA_ISIN)
        );
        vm.prank(OWNER);
        underlying().setUnderlying("META", "Meta Platforms Inc", isin(NVDA_ISIN));

        assertEq(underlying().underlyingTicker(), "META");
        assertEq(underlying().underlyingName(), "Meta Platforms Inc");
        assertAssetIdEq(IAssetIdV1(address(sVault)).assetId(), isin(NVDA_ISIN), "assetId");
        assertEq(vm.load(address(sVault), bytes32(uint256(UNDERLYING_STORAGE_LOCATION) + 4)), bytes32(uint256(200)));
    }

    function testSetUnderlyingNonOwnerReverts(address caller) external {
        vm.assume(caller != OWNER);
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, caller));
        vm.prank(caller);
        underlying().setUnderlying("NVDA", "NVIDIA Corporation", isin(NVDA_ISIN));
    }

    function testSetUnderlyingRejectsContractCallerWithOwnerOrigin() external {
        UnderlyingSetForwarder forwarder = new UnderlyingSetForwarder();
        vm.expectRevert(
            abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, address(forwarder))
        );
        vm.prank(OWNER, OWNER);
        forwarder.forward(underlying(), "NVDA", "NVIDIA Corporation", isin(NVDA_ISIN));
        assertEq(underlying().underlyingTicker(), "");
        assertEq(underlying().underlyingName(), "");
        assertAssetIdEq(IAssetIdV1(address(sVault)).assetId(), emptyAssetId(), "assetId");
    }

    function testSetUnderlyingRejectsNonOwnerSenderWithOwnerOrigin(address caller) external {
        vm.assume(caller != OWNER);
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, caller));
        vm.prank(caller, OWNER);
        underlying().setUnderlying("NVDA", "NVIDIA Corporation", isin(NVDA_ISIN));
        assertEq(underlying().underlyingTicker(), "");
        assertEq(underlying().underlyingName(), "");
        assertAssetIdEq(IAssetIdV1(address(sVault)).assetId(), emptyAssetId(), "assetId");
    }

    /// A ticker init would refuse as a listing is rejected, the empty one included.
    function testSetUnderlyingMalformedTickerReverts() external {
        string[4] memory tickers = ["", "nvda", "NV DA", "AAAAAAAAAAAAAAAAA"];
        for (uint256 i = 0; i < tickers.length; i++) {
            vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingTicker.selector, tickers[i]));
            vm.prank(OWNER);
            underlying().setUnderlying(tickers[i], "NVIDIA Corporation", isin(NVDA_ISIN));
        }
        assertEq(underlying().underlyingTicker(), "");
    }

    function testSetUnderlyingTickerLengthBoundary() external {
        vm.prank(OWNER);
        underlying().setUnderlying("ABCDEFGHIJKLMNOP", "NVIDIA Corporation", isin(NVDA_ISIN));
        assertEq(underlying().underlyingTicker(), "ABCDEFGHIJKLMNOP");

        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingTicker.selector, "ABCDEFGHIJKLMNOPQ"));
        vm.prank(OWNER);
        underlying().setUnderlying("ABCDEFGHIJKLMNOPQ", "NVIDIA Corporation", isin(NVDA_ISIN));
    }

    /// A name init would refuse as a listing is rejected, the empty one included.
    function testSetUnderlyingMalformedNameReverts() external {
        string[6] memory names = [
            "",
            "NVIDIA \"Corporation\"",
            "NVIDIA\\Corporation",
            "NVIDIA\nCorporation",
            "NVIDIA (ST0x)",
            "NVIDIA Corporation (ST0x)"
        ];
        for (uint256 i = 0; i < names.length; i++) {
            vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingName.selector, names[i]));
            vm.prank(OWNER);
            underlying().setUnderlying("NVDA", names[i], isin(NVDA_ISIN));
        }
        assertEq(underlying().underlyingName(), "");
    }

    /// An asset id init would refuse as an asset id is rejected, the empty one included.
    function testSetUnderlyingMalformedAssetIdReverts() external {
        string[3] memory isins = ["", "US67066G1041", "us67066g1040"];
        for (uint256 i = 0; i < isins.length; i++) {
            vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingAssetId.selector, isin(isins[i])));
            vm.prank(OWNER);
            underlying().setUnderlying("NVDA", "NVIDIA Corporation", isin(isins[i]));
        }
        assertAssetIdEq(IAssetIdV1(address(sVault)).assetId(), emptyAssetId(), "assetId");
    }

    /// The checks run ticker, then name, then asset id.
    function testSetUnderlyingChecksInOrder() external {
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingTicker.selector, ""));
        vm.prank(OWNER);
        underlying().setUnderlying("", "", isin(""));
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingName.selector, ""));
        vm.prank(OWNER);
        underlying().setUnderlying("NVDA", "", isin(""));
    }

    /// A non-owner learns nothing from the revert about which input was bad.
    function testSetUnderlyingNonOwnerMalformedRevertsUnauthorized() external {
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, address(this)));
        underlying().setUnderlying("", "", isin(""));
    }

    function testRejectedSetLeavesValuesUntouched() external {
        vm.warp(100);
        vm.prank(OWNER);
        underlying().setUnderlying("NVDA", "NVIDIA Corporation", isin(NVDA_ISIN));
        vm.warp(200);
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingAssetId.selector, isin("US67066G1041")));
        vm.prank(OWNER);
        underlying().setUnderlying("AAPL", "Apple Inc.", isin("US67066G1041"));
        assertEq(underlying().underlyingTicker(), "NVDA");
        assertEq(underlying().underlyingName(), "NVIDIA Corporation");
        assertAssetIdEq(IAssetIdV1(address(sVault)).assetId(), isin(NVDA_ISIN), "assetId");
        assertEq(vm.load(address(sVault), bytes32(uint256(UNDERLYING_STORAGE_LOCATION) + 4)), bytes32(uint256(100)));
    }
}
