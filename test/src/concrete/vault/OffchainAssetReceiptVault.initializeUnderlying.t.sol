// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault, NonCanonicalConfig} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {
    OFFCHAIN_ASSET_RECEIPT_VAULT_CONFIG_V3_TAG,
    OffchainAssetReceiptVaultConfigV4
} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {IOffchainAssetReceiptVaultV1} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {IAuthorizeV1} from "../../../../src/interface/IAuthorizeV1.sol";
import {IUnderlyingAssetV1} from "../../../../src/interface/IUnderlyingAssetV1.sol";
import {
    MalformedUnderlyingTicker,
    MalformedUnderlyingName,
    MalformedUnderlyingIsin
} from "../../../../src/error/ErrUnderlyingAsset.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {Vm} from "forge-std-1.17.0/src/Vm.sol";

contract OffchainAssetReceiptVaultInitializeUnderlyingTest is OffchainAssetReceiptVaultRegistryTest {
    IAuthorizeV1 internal sAuthorizer;

    function setUp() public override {
        super.setUp();
        sAuthorizer = newAuthorizer(OWNER);
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: sAuthorizer}));
    }

    function countLogs(Vm.Log[] memory logs, address emitter, bytes32 topic) internal pure returns (uint256) {
        uint256 seen = 0;
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].emitter == emitter && logs[i].topics[0] == topic) seen++;
        }
        return seen;
    }

    function testInitializeV4EmitsInitializedV4() external {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vm.expectEmit(vaultOfV4(vaultConfig, 0));
        emit IOffchainAssetReceiptVaultV1.OffchainAssetReceiptVaultInitializedV4(
            address(iFactory), vaultConfig, OWNER, sAuthorizer
        );
        vm.expectEmit(vaultOfV4(vaultConfig, 0));
        emit IUnderlyingAssetV1.UnderlyingSet(address(iFactory), "", "", "", "TSLA", "Tesla, Inc.", "US88160R1014");
        deployV4(vaultConfig, 0);
    }

    function testInitializeV4EmitsInitializedV4NotV3() external {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        address vault = vaultOfV4(vaultConfig, 0);
        vm.recordLogs();
        deployV4(vaultConfig, 0);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(
            countLogs(logs, vault, IOffchainAssetReceiptVaultV1.OffchainAssetReceiptVaultInitializedV4.selector), 1
        );
        assertEq(
            countLogs(logs, vault, IOffchainAssetReceiptVaultV1.OffchainAssetReceiptVaultInitializedV3.selector), 0
        );
        assertEq(countLogs(logs, vault, IUnderlyingAssetV1.UnderlyingSet.selector), 1);
    }

    function testInitializeV3EmitsInitializedV3NotV4() external {
        address vault = vaultOf(config(), 0);
        vm.recordLogs();
        deploy(config(), 0);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(
            countLogs(logs, vault, IOffchainAssetReceiptVaultV1.OffchainAssetReceiptVaultInitializedV3.selector), 1
        );
        assertEq(
            countLogs(logs, vault, IOffchainAssetReceiptVaultV1.OffchainAssetReceiptVaultInitializedV4.selector), 0
        );
        assertEq(countLogs(logs, vault, IUnderlyingAssetV1.UnderlyingSet.selector), 0);
    }

    function testInitializeV4StoresUnderlying() external {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        OffchainAssetReceiptVault vault = deployV4(vaultConfig, 0);

        assertEq(address(vault), vaultOfV4(vaultConfig, 0));
        assertEq(vault.underlyingTicker(), "TSLA");
        assertEq(vault.underlyingName(), "Tesla, Inc.");
        assertEq(vault.underlyingIsin(), "US88160R1014");
        assertEq(vault.underlyingTimestamp(), block.timestamp);
        assertEq(vault.owner(), OWNER);
        assertEq(vault.name(), vaultConfig.name);
        assertEq(vault.symbol(), vaultConfig.symbol);
    }

    function testInitializeV4TimestampIsInitializeBlock(uint32 delay) external {
        vm.warp(block.timestamp + delay);
        OffchainAssetReceiptVault vault = deployV4(configV4(), 0);
        assertEq(vault.underlyingTimestamp(), block.timestamp);
    }

    function testInitializeV4MalformedTicker() external {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.underlyingTicker = "tsla";
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingTicker.selector, "tsla"));
        deployV4(vaultConfig, 0);
    }

    function testInitializeV4EmptyTicker() external {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.underlyingTicker = "";
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingTicker.selector, ""));
        deployV4(vaultConfig, 0);
    }

    function testInitializeV4MalformedName() external {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.underlyingName = "Tesla \"Inc\"";
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingName.selector, "Tesla \"Inc\""));
        deployV4(vaultConfig, 0);
    }

    function testInitializeV4EmptyName() external {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.underlyingName = "";
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingName.selector, ""));
        deployV4(vaultConfig, 0);
    }

    function testInitializeV4MalformedIsin() external {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.underlyingIsin = "US88160R1015";
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingIsin.selector, "US88160R1015"));
        deployV4(vaultConfig, 0);
    }

    function testInitializeV4EmptyIsin() external {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.underlyingIsin = "";
        vm.expectRevert(abi.encodeWithSelector(MalformedUnderlyingIsin.selector, ""));
        deployV4(vaultConfig, 0);
    }

    function testInitializeV4TrailingConfigBytes(bytes memory trailing) external {
        vm.assume(trailing.length > 0);
        bytes memory data = bytes.concat(encodeConfigV4(configV4()), trailing);
        vm.expectRevert(abi.encodeWithSelector(NonCanonicalConfig.selector));
        iFactory.beaconProxyDeterministicOpenSalt(address(iVaultBeacon), data, 0);
    }

    /// A V4 config under the V3 tag decodes as a V3 config but is not its
    /// canonical encoding.
    function testInitializeV4ConfigUnderV3Tag() external {
        bytes memory data = abi.encode(OFFCHAIN_ASSET_RECEIPT_VAULT_CONFIG_V3_TAG, configV4());
        vm.expectRevert(abi.encodeWithSelector(NonCanonicalConfig.selector));
        iFactory.beaconProxyDeterministicOpenSalt(address(iVaultBeacon), data, 0);
    }

    function testInitializeV3LeavesUnderlyingEmpty() external {
        OffchainAssetReceiptVault vault = deploy(config(), 0);
        assertEq(vault.underlyingTicker(), "");
        assertEq(vault.underlyingName(), "");
        assertEq(vault.underlyingIsin(), "");
        assertEq(vault.underlyingTimestamp(), 0);
    }
}
