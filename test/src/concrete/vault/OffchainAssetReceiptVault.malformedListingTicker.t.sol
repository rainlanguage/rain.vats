// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2026 S01 Issuer GmbH
pragma solidity =0.8.25;

import {BeaconProxy} from "@openzeppelin-contracts-5.7.0/proxy/beacon/BeaconProxy.sol";
import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {OffchainAssetReceiptVaultConfigV4} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {MalformedListingTicker} from "../../../../src/error/ErrTokenConfig.sol";
import {LibSecurity} from "../../../../src/lib/LibSecurity.sol";

contract OffchainAssetReceiptVaultMalformedListingTickerTest is OffchainAssetReceiptVaultRegistryTest {
    function setUp() public override {
        super.setUp();
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
    }

    function assertInitializeRefuses(string memory listingTicker) internal {
        OffchainAssetReceiptVault vault =
            OffchainAssetReceiptVault(payable(address(new BeaconProxy(address(iVaultBeacon), ""))));
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.assetId.id = "US0378331005";
        vaultConfig.listingName = "Apple Inc.";
        vaultConfig.listingTicker = listingTicker;
        vm.expectRevert(abi.encodeWithSelector(MalformedListingTicker.selector, listingTicker));
        vault.initialize(encodeConfigV4(vaultConfig));
    }

    function testInitializeRefusesAMalformedListingTickerCarryingIt() external {
        assertInitializeRefuses("");
        assertInitializeRefuses("ABCDEFGHIJKLMNOPQ");
        assertInitializeRefuses("aapl");
        assertInitializeRefuses("tAAPL");
        assertInitializeRefuses("AA PL");
        assertInitializeRefuses("AA\"PL");
        assertInitializeRefuses("AA\\PL");
        assertInitializeRefuses("AAPL\n");
        assertInitializeRefuses("BRK/B");
    }

    function testFuzzInitializeRefusesAMalformedListingTickerCarryingIt(string memory listingTicker) external {
        vm.assume(!LibSecurity.tickerWellFormed(bytes(listingTicker)));
        assertInitializeRefuses(listingTicker);
    }
}
