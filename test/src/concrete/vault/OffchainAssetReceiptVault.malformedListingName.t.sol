// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2026 S01 Issuer GmbH
pragma solidity =0.8.25;

import {BeaconProxy} from "@openzeppelin-contracts-5.7.0/proxy/beacon/BeaconProxy.sol";
import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {OffchainAssetReceiptVaultConfigV4} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {MalformedListingName} from "../../../../src/error/ErrTokenConfig.sol";
import {LibSecurity} from "../../../../src/lib/LibSecurity.sol";

contract OffchainAssetReceiptVaultMalformedListingNameTest is OffchainAssetReceiptVaultRegistryTest {
    function setUp() public override {
        super.setUp();
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
    }

    function assertInitializeRefuses(string memory listingName) internal {
        OffchainAssetReceiptVault vault =
            OffchainAssetReceiptVault(payable(address(new BeaconProxy(address(iVaultBeacon), ""))));
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.assetId.id = "US0378331005";
        vaultConfig.listingTicker = "AAPL";
        vaultConfig.listingName = listingName;
        vm.expectRevert(abi.encodeWithSelector(MalformedListingName.selector, listingName));
        vault.initialize(encodeConfigV4(vaultConfig));
    }

    function testInitializeRefusesAMalformedListingNameCarryingIt() external {
        assertInitializeRefuses("");
        assertInitializeRefuses("Apple Inc. ST0x");
        assertInitializeRefuses("Apple Inc. (ST0x)");
        assertInitializeRefuses("ST0x");
        assertInitializeRefuses("Apple \"Inc.\"");
        assertInitializeRefuses("Apple\\Inc.");
        assertInitializeRefuses("Apple\nInc.");
        assertInitializeRefuses(string(hex"4170706c651f"));
        assertInitializeRefuses(string(hex"4170706c657f"));
    }

    function testFuzzInitializeRefusesAMalformedListingNameCarryingIt(string memory listingName) external {
        vm.assume(!LibSecurity.nameWellFormed(bytes(listingName)));
        assertInitializeRefuses(listingName);
    }
}
