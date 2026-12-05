// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2026 S01 Issuer GmbH
pragma solidity =0.8.25;

import {BeaconProxy} from "@openzeppelin-contracts-5.7.0/proxy/beacon/BeaconProxy.sol";
import {UpgradeableBeacon} from "@openzeppelin-contracts-5.7.0/proxy/beacon/UpgradeableBeacon.sol";
import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {OffchainAssetReceiptVaultConfigV4, AssetId} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {MalformedAssetId} from "../../../../src/error/ErrTokenConfig.sol";
import {MalformedUnderlyingAssetId} from "../../../../src/error/ErrUnderlying.sol";
import {LibSecurity} from "../../../../src/lib/LibSecurity.sol";
import {IAssetIdV1} from "../../../../src/interface/IAssetIdV1.sol";
import {IUnderlyingV2} from "../../../../src/interface/IUnderlyingV2.sol";
import {FigiOffchainAssetReceiptVault} from "../../../concrete/FigiOffchainAssetReceiptVault.sol";

/// The concrete vault's `assetIdWellFormed` alone decides which asset ids init
/// and `setUnderlying` accept.
contract OffchainAssetReceiptVaultMalformedAssetIdTest is OffchainAssetReceiptVaultRegistryTest {
    bytes32 internal constant FIGI_KIND = keccak256("FIGI");
    string internal constant FIGI_ID = "BBG000BLNNH6";

    UpgradeableBeacon internal immutable iFigiVaultBeacon;

    constructor() {
        iFigiVaultBeacon = new UpgradeableBeacon(address(new FigiOffchainAssetReceiptVault()), address(this));
    }

    function setUp() public override {
        super.setUp();
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
    }

    function uninitializedVault(UpgradeableBeacon beacon) internal returns (OffchainAssetReceiptVault) {
        return OffchainAssetReceiptVault(payable(address(new BeaconProxy(address(beacon), ""))));
    }

    function configWith(AssetId memory assetId) internal pure returns (OffchainAssetReceiptVaultConfigV4 memory) {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.listingTicker = "AAPL";
        vaultConfig.listingName = "Apple Inc.";
        vaultConfig.assetId = assetId;
        return vaultConfig;
    }

    function assertInitializeRefuses(UpgradeableBeacon beacon, AssetId memory assetId) internal {
        OffchainAssetReceiptVault vault = uninitializedVault(beacon);
        vm.expectRevert(abi.encodeWithSelector(MalformedAssetId.selector, assetId));
        vault.initialize(encodeConfigV4(configWith(assetId)));
    }

    function initializedVault(UpgradeableBeacon beacon, AssetId memory assetId)
        internal
        returns (OffchainAssetReceiptVault)
    {
        OffchainAssetReceiptVault vault = uninitializedVault(beacon);
        vault.initialize(encodeConfigV4(configWith(assetId)));
        return vault;
    }

    function assertSetRefuses(OffchainAssetReceiptVault vault, AssetId memory assetId) internal {
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingAssetId.selector, assetId));
        vm.prank(OWNER);
        IUnderlyingV2(address(vault)).setUnderlying("AAPL", "Apple Inc.", assetId);
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingAssetId.selector, assetId));
        vm.prank(OWNER);
        IUnderlyingV2(address(vault)).setUnderlyingAssetId(assetId);
    }

    function testInitializeRefusesAMalformedIsinCarryingIt() external {
        assertInitializeRefuses(iVaultBeacon, isin(""));
        assertInitializeRefuses(iVaultBeacon, isin("ST0XTESTUS"));
        assertInitializeRefuses(iVaultBeacon, isin("US0378331006"));
        assertInitializeRefuses(iVaultBeacon, isin("us0378331005"));
        assertInitializeRefuses(iVaultBeacon, isin("US03783310051"));
    }

    function testFuzzInitializeRefusesAMalformedIsinCarryingIt(string memory id) external {
        vm.assume(!LibSecurity.isinWellFormed(id));
        assertInitializeRefuses(iVaultBeacon, isin(id));
    }

    /// A well formed ISIN under any other kind is refused.
    function testFuzzInitializeRefusesAKindTheDomainDoesNotAccept(bytes32 kind) external {
        vm.assume(kind != ISIN_KIND);
        assertInitializeRefuses(iVaultBeacon, AssetId({kind: kind, id: "US0378331005"}));
    }

    function testFuzzSetUnderlyingRefusesAKindTheDomainDoesNotAccept(bytes32 kind) external {
        vm.assume(kind != ISIN_KIND);
        OffchainAssetReceiptVault vault = initializedVault(iVaultBeacon, isin("US0378331005"));
        assertSetRefuses(vault, AssetId({kind: kind, id: "US0378331005"}));
    }

    /// Another domain accepts its own kind and id, which the ISIN domain
    /// refuses, and refuses a well formed ISIN.
    function testAnotherDomainAcceptsItsOwnKind() external {
        AssetId memory figi = AssetId({kind: FIGI_KIND, id: FIGI_ID});
        assertInitializeRefuses(iVaultBeacon, figi);
        assertInitializeRefuses(iFigiVaultBeacon, isin("US0378331005"));

        OffchainAssetReceiptVault vault = initializedVault(iFigiVaultBeacon, figi);
        assertAssetIdEq(IAssetIdV1(address(vault)).assetId(), figi, "initialized");

        AssetId memory nextFigi = AssetId({kind: FIGI_KIND, id: "BBG000B9XRY4"});
        vm.prank(OWNER);
        IUnderlyingV2(address(vault)).setUnderlyingAssetId(nextFigi);
        assertAssetIdEq(IAssetIdV1(address(vault)).assetId(), nextFigi, "set");

        assertSetRefuses(vault, isin("US0378331005"));
        assertSetRefuses(initializedVault(iVaultBeacon, isin("US0378331005")), figi);
    }
}
