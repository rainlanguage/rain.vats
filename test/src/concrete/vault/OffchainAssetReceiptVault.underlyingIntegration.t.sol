// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {OffchainAssetReceiptVaultConfigV4} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {IUnderlyingV2} from "../../../../src/interface/IUnderlyingV2.sol";
import {IAssetIdV1} from "../../../../src/interface/IAssetIdV1.sol";
import {IReceiptV3} from "../../../../src/interface/IReceiptV3.sol";
import {TestOffchainAssetReceiptVault} from "../../../concrete/TestOffchainAssetReceiptVault.sol";

/// A vault built by the factory from V4 config, behind the real beacon proxy,
/// reads the listing until the owner sets the underlying, then the set values.
contract OffchainAssetReceiptVaultUnderlyingIntegrationTest is OffchainAssetReceiptVaultRegistryTest {
    string internal constant NVDA_ISIN = "US67066G1040";
    string internal constant META_ISIN = "US30303M1027";
    string internal constant NEW_ISIN = "US0378331005";

    OffchainAssetReceiptVault internal sVault;

    function setUp() public override {
        super.setUp();
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.assetId.id = NVDA_ISIN;
        vaultConfig.listingTicker = "NVDA";
        vaultConfig.listingName = "NVIDIA Corporation";
        sVault = deployV4(vaultConfig, 0);
    }

    /// A set ticker, name and asset id win over the listing and asset id, and the
    /// first set reports what the getters returned, the listing and asset id,
    /// as the old values.
    function testSetUnderlyingOverridesTheListing() external {
        vm.expectEmit(address(sVault));
        emit IUnderlyingV2.UnderlyingSet(
            OWNER, "NVDA", "NVIDIA Corporation", isin(NVDA_ISIN), "NVDX", "NVIDIA Holdings", isin(NEW_ISIN)
        );
        vm.prank(OWNER);
        IUnderlyingV2(address(sVault)).setUnderlying("NVDX", "NVIDIA Holdings", isin(NEW_ISIN));
        assertEq(IUnderlyingV2(address(sVault)).underlyingTicker(), "NVDX");
        assertEq(IUnderlyingV2(address(sVault)).underlyingName(), "NVIDIA Holdings");
        assertAssetIdEq(IAssetIdV1(address(sVault)).assetId(), isin(NEW_ISIN), "assetId");

        vm.expectEmit(address(sVault));
        emit IUnderlyingV2.UnderlyingSet(
            OWNER, "NVDX", "NVIDIA Holdings", isin(NEW_ISIN), "META", "Meta Platforms, Inc.", isin(META_ISIN)
        );
        vm.prank(OWNER);
        IUnderlyingV2(address(sVault)).setUnderlying("META", "Meta Platforms, Inc.", isin(META_ISIN));
    }

    function testUnsetFallsBackToTheListingValues() external view {
        assertEq(IUnderlyingV2(address(sVault)).underlyingTicker(), "NVDA");
        assertEq(IUnderlyingV2(address(sVault)).underlyingName(), "NVIDIA Corporation");
        assertAssetIdEq(IAssetIdV1(address(sVault)).assetId(), isin(NVDA_ISIN), "assetId");
    }

    /// The ERC-1155 receipt builds its name and symbol from the vault's
    /// `symbol()`, which `setUnderlying` leaves alone.
    function testReceiptFollowsVaultSymbol() external {
        IReceiptV3 receipt = IReceiptV3(address(sVault.receipt()));
        string memory receiptSymbolBefore = receipt.symbol();
        string memory receiptNameBefore = receipt.name();
        vm.prank(OWNER);
        IUnderlyingV2(address(sVault)).setUnderlying("NVDX", "NVIDIA Holdings", isin(NEW_ISIN));
        assertEq(receipt.symbol(), receiptSymbolBefore);
        assertEq(receipt.name(), receiptNameBefore);
    }

    /// The underlying ticker, name and asset id and the ERC-20 name and symbol survive a beacon upgrade to another
    /// implementation and the upgrade back.
    function testUnderlyingAndMetadataSurviveABeaconUpgrade() external {
        vm.prank(OWNER);
        IUnderlyingV2(address(sVault)).setUnderlying("NVDA", "NVIDIA Corporation", isin(NEW_ISIN));
        address original = iVaultBeacon.implementation();
        address moved = address(new TestOffchainAssetReceiptVault());
        iVaultBeacon.upgradeTo(moved);
        assertEq(iVaultBeacon.implementation(), moved, "upgraded");
        assertEq(IUnderlyingV2(address(sVault)).underlyingTicker(), "NVDA", "underlying ticker moved");
        assertEq(IUnderlyingV2(address(sVault)).underlyingName(), "NVIDIA Corporation", "underlying name moved");
        assertAssetIdEq(IAssetIdV1(address(sVault)).assetId(), isin(NEW_ISIN), "asset id moved");
        assertEq(sVault.symbol(), configV4().symbol, "symbol moved");
        assertEq(sVault.name(), configV4().name, "name moved");

        iVaultBeacon.upgradeTo(original);
        assertEq(iVaultBeacon.implementation(), original, "upgraded back");
        assertEq(IUnderlyingV2(address(sVault)).underlyingTicker(), "NVDA", "underlying ticker back");
        assertEq(IUnderlyingV2(address(sVault)).underlyingName(), "NVIDIA Corporation", "underlying name back");
        assertAssetIdEq(IAssetIdV1(address(sVault)).assetId(), isin(NEW_ISIN), "asset id back");
        assertEq(sVault.symbol(), configV4().symbol, "symbol back");
        assertEq(sVault.name(), configV4().name, "name back");
    }
}
