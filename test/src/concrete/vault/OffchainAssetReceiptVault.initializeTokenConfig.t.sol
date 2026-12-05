// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {Vm} from "forge-std-1.17.0/src/Vm.sol";
import {BeaconProxy} from "@openzeppelin-contracts-5.7.0/proxy/beacon/BeaconProxy.sol";
import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {
    IOffchainAssetReceiptVaultV1,
    OffchainAssetReceiptVaultConfigV4,
    AssetIdKind
} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {TOKEN_CONFIG_STORAGE_LOCATION} from "../../../../src/lib/LibTokenConfig.sol";

/// @title OffchainAssetReceiptVault initialize token config
/// @notice `initialize` from V4 config stores the listing and emits it with
/// the rest of the config.
contract OffchainAssetReceiptVaultInitializeTokenConfigTest is OffchainAssetReceiptVaultRegistryTest {
    function setUp() public override {
        super.setUp();
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
    }

    function _uninitializedVault() internal returns (OffchainAssetReceiptVault) {
        return OffchainAssetReceiptVault(payable(address(new BeaconProxy(address(iVaultBeacon), ""))));
    }

    function _data() internal pure returns (bytes memory) {
        return encodeConfigV4(configV4());
    }

    /// The kind byte is dirtied first, since ISIN is the zero value.
    function testInitializeStoresAndEmitsTheIsinKind() external {
        OffchainAssetReceiptVault vault = _uninitializedVault();
        bytes32 kindSlot = TOKEN_CONFIG_STORAGE_LOCATION;
        vm.store(address(vault), kindSlot, bytes32(uint256(0xff)));

        vm.recordLogs();
        vault.initialize(_data());
        Vm.Log[] memory logs = vm.getRecordedLogs();

        assertEq(uint8(uint256(vm.load(address(vault), kindSlot))), uint8(AssetIdKind.ISIN), "stored kind");
        uint256 count = 0;
        for (uint256 i = 0; i < logs.length; i++) {
            if (
                logs[i].emitter == address(vault)
                    && logs[i].topics[0] == IOffchainAssetReceiptVaultV1.OffchainAssetReceiptVaultInitializedV4.selector
            ) {
                (, OffchainAssetReceiptVaultConfigV4 memory config,,) =
                    abi.decode(logs[i].data, (address, OffchainAssetReceiptVaultConfigV4, address, address));
                assertEq(uint8(config.assetId.kind), uint8(AssetIdKind.ISIN), "emitted kind");
                count++;
            }
        }
        assertEq(count, 1, "one OffchainAssetReceiptVaultInitializedV4");
    }

    /// The same vault then accepts the ISIN data, so the kind word alone is
    /// refused.
    function testFuzzInitializeRefusesANonIsinKindWord(uint256 kind) external {
        kind = bound(kind, uint256(AssetIdKind.ISIN) + 1, type(uint256).max);
        OffchainAssetReceiptVault vault = _uninitializedVault();
        bytes memory data = _data();
        // Tag, config offset, then the config head of nine words; the
        // assetId offset is the seventh and its tuple's first word is the kind.
        uint256 isinWord;
        assembly ("memory-safe") {
            let configHead := add(data, 0x60)
            let kindPointer := add(configHead, mload(add(configHead, 0xc0)))
            isinWord := mload(kindPointer)
            mstore(kindPointer, kind)
        }
        assertEq(isinWord, uint256(AssetIdKind.ISIN), "kind word");

        // abi.decode's enum check reverts without data.
        vm.expectRevert(bytes(""));
        vault.initialize(data);

        vault.initialize(_data());
    }

    /// Authority, RBAC name, receipt-beacon name and metadata are emitted
    /// unchanged, beside the name, symbol and listing.
    function testInitializePassesTheConfigThrough() external {
        OffchainAssetReceiptVaultConfigV4 memory config = _config("US0378331005", "AAPL", "Apple Inc.");
        config.metadata = abi.encode(keccak256("st0x.test.metadata"), bytes("payload"));
        OffchainAssetReceiptVault vault = _uninitializedVault();

        vm.recordLogs();
        vault.initialize(encodeConfigV4(config));
        Vm.Log[] memory logs = vm.getRecordedLogs();

        uint256 count = 0;
        for (uint256 i = 0; i < logs.length; i++) {
            if (
                logs[i].emitter == address(vault)
                    && logs[i].topics[0] == IOffchainAssetReceiptVaultV1.OffchainAssetReceiptVaultInitializedV4.selector
            ) {
                (, OffchainAssetReceiptVaultConfigV4 memory v4,,) =
                    abi.decode(logs[i].data, (address, OffchainAssetReceiptVaultConfigV4, address, address));
                assertEq(v4.name, config.name);
                assertEq(v4.symbol, config.symbol);
                assertEq(v4.authority, AUTHORITY);
                assertEq(v4.rbacName, RBAC_NAME);
                assertEq(v4.receiptBeaconName, RECEIPT_BEACON_NAME);
                assertEq(v4.metadata, config.metadata);
                count++;
            }
        }
        assertEq(count, 1, "one OffchainAssetReceiptVaultInitializedV4");
    }

    function _config(string memory assetId, string memory listingTicker, string memory listingName)
        internal
        pure
        returns (OffchainAssetReceiptVaultConfigV4 memory)
    {
        OffchainAssetReceiptVaultConfigV4 memory config = configV4();
        config.assetId.id = assetId;
        config.listingTicker = listingTicker;
        config.listingName = listingName;
        return config;
    }

    function _loadString(address account, uint256 slot) internal view returns (string memory) {
        uint256 word = uint256(vm.load(account, bytes32(slot)));
        if (word & 1 == 0) {
            bytes memory inlined = new bytes((word & 0xff) / 2);
            for (uint256 i = 0; i < inlined.length; i++) {
                inlined[i] = bytes32(word)[i];
            }
            return string(inlined);
        }
        bytes memory spilled = new bytes((word - 1) / 2);
        uint256 base = uint256(keccak256(abi.encode(slot)));
        for (uint256 i = 0; i < spilled.length; i++) {
            spilled[i] = vm.load(account, bytes32(base + i / 32))[i % 32];
        }
        return string(spilled);
    }

    function _assertInitializeStoresAndEmits(OffchainAssetReceiptVaultConfigV4 memory config) internal {
        OffchainAssetReceiptVault vault = _uninitializedVault();
        uint256 location = uint256(TOKEN_CONFIG_STORAGE_LOCATION);

        vm.recordLogs();
        vault.initialize(encodeConfigV4(config));
        Vm.Log[] memory logs = vm.getRecordedLogs();

        assertEq(_loadString(address(vault), location + 1), config.assetId.id, "stored assetId");
        assertEq(_loadString(address(vault), location + 2), config.listingTicker, "stored listingTicker");
        assertEq(_loadString(address(vault), location + 3), config.listingName, "stored listingName");
        uint256 count = 0;
        for (uint256 i = 0; i < logs.length; i++) {
            if (
                logs[i].emitter == address(vault)
                    && logs[i].topics[0] == IOffchainAssetReceiptVaultV1.OffchainAssetReceiptVaultInitializedV4.selector
            ) {
                (address sender, OffchainAssetReceiptVaultConfigV4 memory emitted,,) =
                    abi.decode(logs[i].data, (address, OffchainAssetReceiptVaultConfigV4, address, address));
                assertEq(sender, address(this), "emitted sender");
                assertEq(abi.encode(emitted), abi.encode(config), "emitted config");
                count++;
            }
        }
        assertEq(count, 1, "one OffchainAssetReceiptVaultInitializedV4");
    }

    /// The second name is longer than a storage word.
    function testInitializeStoresAndEmitsTheListing() external {
        _assertInitializeStoresAndEmits(_config("US0378331005", "AAPL", "Apple Inc."));
        _assertInitializeStoresAndEmits(_config("US78464A8541", "SPYM", "State Street SPDR Portfolio S&P 500 ETF"));
    }
}
