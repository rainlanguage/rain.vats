// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2026 S01 Issuer GmbH
pragma solidity =0.8.25;

import {BeaconProxy} from "@openzeppelin-contracts-5.7.0/proxy/beacon/BeaconProxy.sol";
import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {OffchainAssetReceiptVaultConfigV4} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {MalformedAssetId} from "../../../../src/error/ErrTokenConfig.sol";
import {LibSecurity} from "../../../../src/lib/LibSecurity.sol";

contract OffchainAssetReceiptVaultMalformedAssetIdTest is OffchainAssetReceiptVaultRegistryTest {
    function setUp() public override {
        super.setUp();
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
    }

    function assertInitializeRefuses(string memory assetId) internal {
        OffchainAssetReceiptVault vault =
            OffchainAssetReceiptVault(payable(address(new BeaconProxy(address(iVaultBeacon), ""))));
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.listingTicker = "AAPL";
        vaultConfig.listingName = "Apple Inc.";
        vaultConfig.assetId.id = assetId;
        vm.expectRevert(abi.encodeWithSelector(MalformedAssetId.selector, assetId));
        vault.initialize(encodeConfigV4(vaultConfig));
    }

    function testInitializeRefusesAMalformedAssetIdCarryingIt() external {
        assertInitializeRefuses("");
        assertInitializeRefuses("ST0XTESTUS");
        assertInitializeRefuses("US0378331006");
        assertInitializeRefuses("us0378331005");
        assertInitializeRefuses("US03783310051");
    }

    function testFuzzInitializeRefusesAMalformedAssetIdCarryingIt(string memory assetId) external {
        vm.assume(!LibSecurity.isinWellFormed(assetId));
        assertInitializeRefuses(assetId);
    }
}
