// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {OffchainAssetReceiptVaultConfigV4, AssetId} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {IUnderlyingV2} from "../../../../src/interface/IUnderlyingV2.sol";
import {IAssetIdV1} from "../../../../src/interface/IAssetIdV1.sol";

/// Which of the override and the listing values every ticker, name and asset id
/// read resolves to, for vaults behind the real beacon proxy.
contract OffchainAssetReceiptVaultUnderlyingReadRuleTest is OffchainAssetReceiptVaultRegistryTest {
    string internal constant LISTING_TICKER = "NVDA";
    string internal constant LISTING_NAME = "NVIDIA Corporation";
    string internal constant LISTING_ISIN = "US67066G1040";
    string internal constant OVERRIDE_TICKER = "NVDO";
    string internal constant OVERRIDE_NAME = "NVIDIA Overridden";
    string internal constant OVERRIDE_ISIN = "US30303M1027";

    OffchainAssetReceiptVault internal sVault;

    function setUp() public override {
        super.setUp();
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.assetId.id = LISTING_ISIN;
        vaultConfig.listingTicker = LISTING_TICKER;
        vaultConfig.listingName = LISTING_NAME;
        sVault = deployV4(vaultConfig, 0);
    }

    /// A vault initialized from V3 data, which carries no listing.
    function newLegacyVault() internal returns (OffchainAssetReceiptVault) {
        return deploy(config(), 0);
    }

    function setOverrideAt(OffchainAssetReceiptVault vault, uint256 timestamp) internal {
        vm.warp(timestamp);
        vm.prank(OWNER);
        IUnderlyingV2(address(vault)).setUnderlying(OVERRIDE_TICKER, OVERRIDE_NAME, isin(OVERRIDE_ISIN));
    }

    function assertResolves(
        OffchainAssetReceiptVault vault,
        string memory ticker,
        string memory name,
        string memory isinId
    ) internal view {
        assertEq(IUnderlyingV2(address(vault)).underlyingTicker(), ticker, "underlyingTicker");
        assertEq(IUnderlyingV2(address(vault)).underlyingName(), name, "underlyingName");
        assertAssetIdEq(IAssetIdV1(address(vault)).assetId(), isin(isinId), "assetId");
    }

    function assertResolvesToOverride(OffchainAssetReceiptVault vault) internal view {
        assertResolves(vault, OVERRIDE_TICKER, OVERRIDE_NAME, OVERRIDE_ISIN);
    }

    function assertResolvesToListing(OffchainAssetReceiptVault vault) internal view {
        assertResolves(vault, LISTING_TICKER, LISTING_NAME, LISTING_ISIN);
    }

    function testNoOverrideReadsListingValues() external view {
        assertResolvesToListing(sVault);
    }

    /// An override applies at any age.
    function testOverrideAppliesAtAnyAge(uint256 timestamp) external {
        timestamp = bound(timestamp, 1, type(uint64).max);
        setOverrideAt(sVault, timestamp);
        assertResolvesToOverride(sVault);
    }

    /// The rule as one oracle over override and age.
    function testReadRuleMatchesOracle(bool hasOverride, uint256 timestamp) external {
        timestamp = bound(timestamp, 1, type(uint64).max);
        if (hasOverride) setOverrideAt(sVault, timestamp);

        if (hasOverride) {
            assertResolvesToOverride(sVault);
        } else {
            assertResolvesToListing(sVault);
        }
    }

    function testLegacyVaultWithoutOverrideKeepsItsStoredNames() external {
        OffchainAssetReceiptVault legacy = newLegacyVault();
        assertEq(IUnderlyingV2(address(legacy)).underlyingTicker(), "");
        assertEq(IUnderlyingV2(address(legacy)).underlyingName(), "");
        assertAssetIdEq(IAssetIdV1(address(legacy)).assetId(), AssetId({kind: bytes32(0), id: ""}), "assetId");
        assertEq(legacy.symbol(), config().symbol);
        assertEq(legacy.name(), config().name);
    }

    function testLegacyVaultOverrideApplies(uint256 timestamp) external {
        timestamp = bound(timestamp, 1, type(uint64).max);
        OffchainAssetReceiptVault legacy = newLegacyVault();
        setOverrideAt(legacy, timestamp);
        assertResolvesToOverride(legacy);
    }
}
