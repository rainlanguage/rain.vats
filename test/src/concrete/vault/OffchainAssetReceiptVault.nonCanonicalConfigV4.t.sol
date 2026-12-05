// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2026 S01 Issuer GmbH
pragma solidity =0.8.25;

import {BeaconProxy} from "@openzeppelin-contracts-5.7.0/proxy/beacon/BeaconProxy.sol";
import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault, NonCanonicalConfig} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {
    OffchainAssetReceiptVaultConfigV4,
    OFFCHAIN_ASSET_RECEIPT_VAULT_CONFIG_V4_TAG
} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";

contract OffchainAssetReceiptVaultNonCanonicalConfigV4Test is OffchainAssetReceiptVaultRegistryTest {
    function canonical() internal pure returns (bytes memory) {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.assetId.id = "US0378331005";
        vaultConfig.listingTicker = "AAPL";
        vaultConfig.listingName = "Apple Inc.";
        return encodeConfigV4(vaultConfig);
    }

    function tail(bytes memory data, uint256 from) internal pure returns (bytes memory) {
        bytes memory out = new bytes(data.length - from);
        for (uint256 i = 0; i < out.length; i++) {
            out[i] = data[from + i];
        }
        return out;
    }

    /// `data` decodes to the canonical config, so only its encoding is refused.
    function assertInitializeRefuses(bytes memory data) internal {
        (bytes32 tag, OffchainAssetReceiptVaultConfigV4 memory config) =
            abi.decode(data, (bytes32, OffchainAssetReceiptVaultConfigV4));
        assertEq(abi.encode(tag, config), canonical(), "decodes to the canonical config");
        assertNotEq(data, canonical(), "encoding");

        OffchainAssetReceiptVault vault =
            OffchainAssetReceiptVault(payable(address(new BeaconProxy(address(iVaultBeacon), ""))));
        vm.expectRevert(abi.encodeWithSelector(NonCanonicalConfig.selector));
        vault.initialize(data);
    }

    function withGap(bytes32 gap) internal pure returns (bytes memory) {
        return
            bytes.concat(
                OFFCHAIN_ASSET_RECEIPT_VAULT_CONFIG_V4_TAG, bytes32(uint256(0x60)), gap, tail(canonical(), 0x40)
            );
    }

    /// The listing ticker's offset is the eighth word of the config head.
    function withDirtyTickerPadding(uint224 dirt) internal pure returns (bytes memory) {
        bytes memory data = canonical();
        assembly ("memory-safe") {
            let configHead := add(data, 0x60)
            let tickerContent := add(add(configHead, mload(add(configHead, 0xe0))), 0x20)
            mstore(tickerContent, or(mload(tickerContent), dirt))
        }
        return data;
    }

    function testInitializeRefusesTrailingBytes() external {
        assertInitializeRefuses(bytes.concat(canonical(), hex"00"));
        assertInitializeRefuses(bytes.concat(canonical(), bytes32(0)));
    }

    function testFuzzInitializeRefusesTrailingBytes(bytes memory trailing) external {
        vm.assume(trailing.length > 0);
        assertInitializeRefuses(bytes.concat(canonical(), trailing));
    }

    function testInitializeRefusesANonCanonicalEncoding() external {
        assertInitializeRefuses(withGap(bytes32(0)));
        assertInitializeRefuses(withDirtyTickerPadding(1));
    }

    function testFuzzInitializeRefusesAGapBeforeTheConfig(bytes32 gap) external {
        assertInitializeRefuses(withGap(gap));
    }

    function testFuzzInitializeRefusesDirtyTickerPadding(uint224 dirt) external {
        vm.assume(dirt != 0);
        assertInitializeRefuses(withDirtyTickerPadding(dirt));
    }
}
