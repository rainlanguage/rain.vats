// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault, NonCanonicalConfig} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {
    IOffchainAssetReceiptVaultV1,
    OffchainAssetReceiptVaultConfigV4,
    OFFCHAIN_ASSET_RECEIPT_VAULT_CONFIG_V4_TAG
} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {IAuthorizeV1} from "../../../../src/interface/IAuthorizeV1.sol";
import {DomainRecordingOffchainAssetReceiptVault} from "../../../concrete/DomainRecordingOffchainAssetReceiptVault.sol";
import {
    DomainRefusingOffchainAssetReceiptVault,
    DomainRefused
} from "../../../concrete/DomainRefusingOffchainAssetReceiptVault.sol";
import {UpgradeableBeacon} from "@openzeppelin-contracts-5.7.0/proxy/beacon/UpgradeableBeacon.sol";
import {BeaconProxy} from "@openzeppelin-contracts-5.7.0/proxy/beacon/BeaconProxy.sol";
import {Vm} from "forge-std-1.17.0/src/Vm.sol";

contract OffchainAssetReceiptVaultInitializeDomainTest is OffchainAssetReceiptVaultRegistryTest {
    function recordingVault() internal returns (address) {
        UpgradeableBeacon beacon =
            new UpgradeableBeacon(address(new DomainRecordingOffchainAssetReceiptVault()), address(this));
        return address(new BeaconProxy(address(beacon), ""));
    }

    /// The `DomainInitialized` and V4 events `vault` emitted, as indexes into
    /// `logs`, requiring at most one of each.
    function domainLogs(Vm.Log[] memory logs, address vault)
        internal
        pure
        returns (uint256, uint256, uint256)
    {
        uint256 domainCount = 0;
        uint256 domainIndex = 0;
        uint256 v4Index = 0;
        bool v4Seen = false;
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].emitter != vault || logs[i].topics.length == 0) {
                continue;
            }
            if (logs[i].topics[0] == DomainRecordingOffchainAssetReceiptVault.DomainInitialized.selector) {
                domainCount++;
                domainIndex = i;
            } else if (
                logs[i].topics[0] == IOffchainAssetReceiptVaultV1.OffchainAssetReceiptVaultInitializedV4.selector
            ) {
                assertFalse(v4Seen);
                v4Seen = true;
                v4Index = i;
            }
        }
        return (domainCount, domainIndex, v4Index);
    }

    /// The hook gets exactly `domainConfig`, once, after the V4 event, with
    /// owner, authorizer and receipt already set.
    function testV4PassesDomainConfigToHookOnceAfterSetup(bytes memory domainConfig, address caller) external {
        IAuthorizeV1 authorizer = newAuthorizer(OWNER);
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: authorizer}));
        address vault = recordingVault();

        vm.recordLogs();
        vm.prank(caller);
        OffchainAssetReceiptVault(payable(vault)).initialize(encodeConfigV4(configV4(domainConfig)));
        Vm.Log[] memory logs = vm.getRecordedLogs();

        (uint256 domainCount, uint256 domainIndex, uint256 v4Index) = domainLogs(logs, vault);
        assertEq(domainCount, 1);
        assertGt(domainIndex, v4Index);
        assertEq(logs[domainIndex].data, abi.encode(domainConfig, OWNER, authorizer, receiptOf(vault)));
    }

    /// The V4 event carries the exact config, the factory as sender, and the
    /// bound owner and authorizer.
    function testV4EmitsInitializedV4(bytes memory domainConfig) external {
        IAuthorizeV1 authorizer = newAuthorizer(OWNER);
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: authorizer}));
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4(domainConfig);

        address predicted = vaultOfV4(vaultConfig, 0);
        vm.expectEmit(predicted);
        emit IOffchainAssetReceiptVaultV1.OffchainAssetReceiptVaultInitializedV4(
            address(iFactory), vaultConfig, OWNER, authorizer
        );
        OffchainAssetReceiptVault vault = deployV4(vaultConfig, 0);

        assertEq(address(vault), predicted);
        assertEq(vault.owner(), OWNER);
        assertEq(address(vault.authorizer()), address(authorizer));
    }

    /// A hook that reverts reverts the whole V4 initialization.
    function testV4DomainRefusalRevertsInitialize(bytes memory domainConfig) external {
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
        UpgradeableBeacon beacon =
            new UpgradeableBeacon(address(new DomainRefusingOffchainAssetReceiptVault()), address(this));
        OffchainAssetReceiptVault vault =
            OffchainAssetReceiptVault(payable(address(new BeaconProxy(address(beacon), ""))));
        vm.expectRevert(abi.encodeWithSelector(DomainRefused.selector, domainConfig));
        vault.initialize(encodeConfigV4(configV4(domainConfig)));
    }

    /// Trailing bytes after the canonical V4 config revert.
    function testV4TrailingConfigBytes(bytes memory domainConfig, bytes memory trailing) external {
        vm.assume(trailing.length > 0);
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
        bytes memory data = bytes.concat(encodeConfigV4(configV4(domainConfig)), trailing);
        vm.expectRevert(abi.encodeWithSelector(NonCanonicalConfig.selector));
        iFactory.beaconProxyDeterministicOpenSalt(address(iVaultBeacon), data, 0);
    }

    /// A V4 config behind a non-canonical tuple offset decodes to the same
    /// config but reverts.
    function testV4NonCanonicalOffset(bytes memory domainConfig, bytes32 gap) external {
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4(domainConfig);
        bytes memory tuple = abi.encode(vaultConfig);
        bytes memory body = new bytes(tuple.length - 0x20);
        for (uint256 i = 0; i < body.length; i++) {
            body[i] = tuple[i + 0x20];
        }
        bytes memory data = bytes.concat(OFFCHAIN_ASSET_RECEIPT_VAULT_CONFIG_V4_TAG, bytes32(uint256(0x60)), gap, body);

        (bytes32 version, OffchainAssetReceiptVaultConfigV4 memory decoded) =
            abi.decode(data, (bytes32, OffchainAssetReceiptVaultConfigV4));
        assertEq(abi.encode(version, decoded), encodeConfigV4(vaultConfig));

        vm.expectRevert(abi.encodeWithSelector(NonCanonicalConfig.selector));
        iFactory.beaconProxyDeterministicOpenSalt(address(iVaultBeacon), data, 0);
    }

    /// Two V4 configs differing only in `domainConfig` deploy at different
    /// addresses through the factory.
    function testV4AddressCommitsToDomainConfig(bytes memory a, bytes memory b) external {
        vm.assume(keccak256(a) != keccak256(b));
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
        OffchainAssetReceiptVault vaultA = deployV4(configV4(a), 0);
        OffchainAssetReceiptVault vaultB = deployV4(configV4(b), 0);
        assertEq(address(vaultA), vaultOfV4(configV4(a), 0));
        assertEq(address(vaultB), vaultOfV4(configV4(b), 0));
        assertTrue(address(vaultA) != address(vaultB));
    }

    /// V3 initialization never calls the hook.
    function testV3NeverCallsDomainHook() external {
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
        address vault = recordingVault();

        vm.recordLogs();
        OffchainAssetReceiptVault(payable(vault)).initialize(encodeConfig(config()));
        (uint256 domainCount,,) = domainLogs(vm.getRecordedLogs(), vault);
        assertEq(domainCount, 0);
        assertEq(OffchainAssetReceiptVault(payable(vault)).owner(), OWNER);
    }
}
