// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2026 S01 Issuer GmbH
pragma solidity =0.8.25;

import {Vm} from "forge-std-1.17.0/src/Test.sol";
import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {OffchainAssetReceiptVaultConfigV4, AssetId} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {IAssetIdV1} from "../../../../src/interface/IAssetIdV1.sol";
import {IUnderlyingV2} from "../../../../src/interface/IUnderlyingV2.sol";

/// `assetId()` reads the current asset id: the override once set, else the
/// initialized asset id.
contract OffchainAssetReceiptVaultAssetIdTest is OffchainAssetReceiptVaultRegistryTest {
    string internal constant INIT_ISIN = "US67066G1040";
    string internal constant OVERRIDE_ISIN = "US30303M1027";

    OffchainAssetReceiptVault internal sVault;

    function setUp() public override {
        super.setUp();
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
        sVault = newVault(INIT_ISIN, "NVDA", "NVIDIA Corporation");
    }

    function isin(string memory id) internal pure returns (AssetId memory) {
        return AssetId({kind: ISIN_KIND, id: id});
    }

    function newVault(string memory assetId, string memory listingTicker, string memory listingName)
        internal
        returns (OffchainAssetReceiptVault)
    {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.assetId.id = assetId;
        vaultConfig.listingTicker = listingTicker;
        vaultConfig.listingName = listingName;
        return deployV4(vaultConfig, 0);
    }

    function assertAssetId(OffchainAssetReceiptVault vault, AssetId memory expected, string memory err)
        internal
        view
    {
        AssetId memory actual = IAssetIdV1(address(vault)).assetId();
        assertEq(actual.kind, expected.kind, err);
        assertEq(actual.id, expected.id, err);
    }

    function setOverrideAt(uint256 timestamp) internal {
        vm.warp(timestamp);
        vm.prank(OWNER);
        IUnderlyingV2(address(sVault)).setUnderlying("NVDO", "NVIDIA Overridden", isin(OVERRIDE_ISIN));
    }

    function testNoOverrideReadsTheInitializedAssetId() external {
        OffchainAssetReceiptVault aapl = newVault("US0378331005", "AAPL", "Apple Inc.");
        assertAssetId(sVault, isin(INIT_ISIN), "nvda");
        assertAssetId(aapl, isin("US0378331005"), "aapl");
    }

    function testOverrideWinsAtAnyAge(uint256 timestamp) external {
        timestamp = bound(timestamp, 1, type(uint64).max);
        setOverrideAt(timestamp);
        assertAssetId(sVault, isin(OVERRIDE_ISIN), "override");
    }

    /// `assetId()` reports each `setUnderlying` asset id, and only on the vault it was set on.
    function testAssetIdFollowsSetUnderlyingAssetId() external {
        OffchainAssetReceiptVault aapl = newVault("US0378331005", "AAPL", "Apple Inc.");
        vm.prank(OWNER);
        IUnderlyingV2(address(sVault)).setUnderlying("NVDQ", "NVIDIA Corp", isin(OVERRIDE_ISIN));
        assertAssetId(sVault, isin(OVERRIDE_ISIN), "first set");
        vm.prank(OWNER);
        IUnderlyingV2(address(sVault)).setUnderlying("NVDQ", "NVIDIA Corp", isin(INIT_ISIN));
        assertAssetId(sVault, isin(INIT_ISIN), "second set");
        assertAssetId(aapl, isin("US0378331005"), "other vault");
    }

    /// `UnderlyingSet`'s old asset id is `assetId()` before the update: the initialized asset id on the first set,
    /// the previous override after.
    function testUnderlyingSetOldAssetIdIsThePriorAssetId() external {
        string[2] memory newIsins = [OVERRIDE_ISIN, INIT_ISIN];
        string[2] memory priors = [INIT_ISIN, OVERRIDE_ISIN];
        for (uint256 i = 0; i < newIsins.length; i++) {
            assertAssetId(sVault, isin(priors[i]), "prior");
            vm.recordLogs();
            vm.prank(OWNER);
            IUnderlyingV2(address(sVault)).setUnderlying("NVDA", "NVIDIA Corporation", isin(newIsins[i]));
            Vm.Log[] memory logs = vm.getRecordedLogs();
            assertEq(logs.length, 1);
            assertEq(logs[0].topics[0], IUnderlyingV2.UnderlyingSet.selector);
            (,, AssetId memory oldAssetId,,, AssetId memory newAssetId) =
                abi.decode(logs[0].data, (string, string, AssetId, string, string, AssetId));
            assertEq(oldAssetId.kind, ISIN_KIND);
            assertEq(oldAssetId.id, priors[i]);
            assertEq(newAssetId.kind, ISIN_KIND);
            assertEq(newAssetId.id, newIsins[i]);
        }
    }
}
