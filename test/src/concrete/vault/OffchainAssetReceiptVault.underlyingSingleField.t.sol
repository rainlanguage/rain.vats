// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2026 S01 Issuer GmbH
pragma solidity =0.8.25;

import {Vm} from "forge-std-1.17.0/src/Test.sol";
import {OwnableUpgradeable} from "@openzeppelin-contracts-upgradeable-5.7.0/access/OwnableUpgradeable.sol";
import {OffchainAssetReceiptVaultRegistryTest} from "../../../abstract/OffchainAssetReceiptVaultRegistryTest.sol";
import {OffchainAssetReceiptVault} from "../../../../src/abstract/OffchainAssetReceiptVault.sol";
import {OffchainAssetReceiptVaultConfigV4, AssetId} from "../../../../src/interface/IOffchainAssetReceiptVaultV1.sol";
import {OffchainAssetReceiptVaultRbacV1} from "../../../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {IUnderlyingV2} from "../../../../src/interface/IUnderlyingV2.sol";
import {IAssetIdV1} from "../../../../src/interface/IAssetIdV1.sol";
import {
    MalformedUnderlyingTicker,
    MalformedUnderlyingName,
    MalformedUnderlyingAssetId
} from "../../../../src/error/ErrUnderlying.sol";
import {LibSecurity, UNDERLYING_STORAGE_LOCATION} from "../../../../src/lib/LibSecurity.sol";

/// `setUnderlyingTicker`, `setUnderlyingName` and `setUnderlyingAssetId` on
/// vaults built by the factory from V4 config.
contract OffchainAssetReceiptVaultUnderlyingSingleFieldTest is OffchainAssetReceiptVaultRegistryTest {
    string internal constant NVDA_ISIN = "US67066G1040";
    string internal constant META_ISIN = "US30303M1027";
    string internal constant AAPL_ISIN = "US0378331005";

    uint256 internal constant TICKER = 0;
    uint256 internal constant NAME = 1;
    uint256 internal constant ASSET_ID = 2;

    function setUp() public override {
        super.setUp();
        bind(AUTHORITY, RBAC_NAME, OffchainAssetReceiptVaultRbacV1({owner: OWNER, authorizer: newAuthorizer(OWNER)}));
    }

    /// A token listing NVDA_ISIN as "NVDA" / "NVIDIA Corporation".
    function newToken() internal returns (OffchainAssetReceiptVault) {
        OffchainAssetReceiptVaultConfigV4 memory vaultConfig = configV4();
        vaultConfig.assetId.id = NVDA_ISIN;
        vaultConfig.listingTicker = "NVDA";
        vaultConfig.listingName = "NVIDIA Corporation";
        return deployV4(vaultConfig, 0);
    }

    function setField(OffchainAssetReceiptVault token, uint256 field, string memory value) internal {
        if (field == TICKER) {
            IUnderlyingV2(address(token)).setUnderlyingTicker(value);
        } else if (field == NAME) {
            IUnderlyingV2(address(token)).setUnderlyingName(value);
        } else {
            IUnderlyingV2(address(token)).setUnderlyingAssetId(isin(value));
        }
    }

    function current(OffchainAssetReceiptVault token) internal view returns (string[3] memory) {
        return [
            IUnderlyingV2(address(token)).underlyingTicker(),
            IUnderlyingV2(address(token)).underlyingName(),
            IAssetIdV1(address(token)).assetId().id
        ];
    }

    function storedTimestamp(OffchainAssetReceiptVault token) internal view returns (uint256) {
        return uint256(vm.load(address(token), bytes32(uint256(UNDERLYING_STORAGE_LOCATION) + 4)));
    }

    function wellFormedTicker(bytes32 seed, uint256 length) internal pure returns (string memory) {
        bytes memory alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.";
        bytes memory ticker = new bytes(bound(length, 1, 16));
        for (uint256 byteIndex = 0; byteIndex < ticker.length; byteIndex++) {
            ticker[byteIndex] = alphabet[uint8(seed[byteIndex]) % alphabet.length];
        }
        return string(ticker);
    }

    function wellFormedName(bytes memory seed) internal pure returns (string memory) {
        bytes memory name = new bytes(seed.length);
        for (uint256 byteIndex = 0; byteIndex < name.length; byteIndex++) {
            bytes1 printable = bytes1(0x20 + uint8(seed[byteIndex]) % 0x5f);
            name[byteIndex] = printable == "\"" || printable == "\\" ? bytes1(0x20) : printable;
        }
        vm.assume(LibSecurity.nameWellFormed(name));
        return string(name);
    }

    function wellFormedIsin(uint256 index) internal pure returns (string memory) {
        string[3] memory isins = [NVDA_ISIN, META_ISIN, AAPL_ISIN];
        return isins[index % isins.length];
    }

    function newValues(bytes32 tickerSeed, uint256 tickerLength, bytes memory nameSeed, uint256 isinIndex)
        internal
        pure
        returns (string[3] memory)
    {
        return [wellFormedTicker(tickerSeed, tickerLength), wellFormedName(nameSeed), wellFormedIsin(isinIndex)];
    }

    function assertSetsOnlyField(OffchainAssetReceiptVault token, uint256 field, string memory value, uint256 timestamp)
        internal
    {
        string[3] memory before = current(token);
        string[3] memory expected = [before[TICKER], before[NAME], before[ASSET_ID]];
        expected[field] = value;

        vm.warp(timestamp);
        vm.recordLogs();
        vm.prank(OWNER);
        setField(token, field, value);
        Vm.Log[] memory logs = vm.getRecordedLogs();

        string[3] memory got = current(token);
        for (uint256 other = 0; other < 3; other++) {
            assertEq(got[other], expected[other]);
        }
        assertEq(IAssetIdV1(address(token)).assetId().kind, ISIN_KIND);
        assertEq(storedTimestamp(token), timestamp);

        assertEq(logs.length, 1);
        assertEq(logs[0].emitter, address(token));
        assertEq(logs[0].topics.length, 2);
        assertEq(logs[0].topics[0], IUnderlyingV2.UnderlyingSet.selector);
        assertEq(logs[0].topics[1], bytes32(uint256(uint160(OWNER))));
        assertEq(
            logs[0].data,
            abi.encode(
                before[TICKER],
                before[NAME],
                isin(before[ASSET_ID]),
                expected[TICKER],
                expected[NAME],
                isin(expected[ASSET_ID])
            )
        );
    }

    function testSingleFieldSetterOnAFreshToken(
        bytes32 tickerSeed,
        uint256 tickerLength,
        bytes memory nameSeed,
        uint256 isinIndex,
        uint32 timestamp
    ) external {
        vm.assume(timestamp > 0);
        string[3] memory values = newValues(tickerSeed, tickerLength, nameSeed, isinIndex);
        uint256 fresh = vm.snapshotState();
        for (uint256 field = 0; field < 3; field++) {
            vm.revertToState(fresh);
            OffchainAssetReceiptVault token = newToken();
            string[3] memory listing = current(token);
            assertEq(listing[TICKER], "NVDA");
            assertEq(listing[NAME], "NVIDIA Corporation");
            assertEq(listing[ASSET_ID], NVDA_ISIN);
            assertEq(storedTimestamp(token), 0);
            assertSetsOnlyField(token, field, values[field], timestamp);
        }
    }

    function testSingleFieldSetterAfterAnOverride(
        bytes32 tickerSeed,
        uint256 tickerLength,
        bytes memory nameSeed,
        uint256 isinIndex,
        uint32 overrideTimestamp,
        uint32 timestamp
    ) external {
        string[3] memory values = newValues(tickerSeed, tickerLength, nameSeed, isinIndex);
        vm.assume(overrideTimestamp > 0 && timestamp > 0 && overrideTimestamp != timestamp);
        uint256 fresh = vm.snapshotState();
        for (uint256 field = 0; field < 3; field++) {
            vm.revertToState(fresh);
            OffchainAssetReceiptVault token = newToken();
            vm.warp(overrideTimestamp);
            vm.prank(OWNER);
            IUnderlyingV2(address(token)).setUnderlying("FB", "Meta Platforms, Inc.", isin(META_ISIN));
            assertEq(storedTimestamp(token), overrideTimestamp);
            string[3] memory overridden = current(token);
            assertEq(overridden[TICKER], "FB");
            assertEq(overridden[NAME], "Meta Platforms, Inc.");
            assertEq(overridden[ASSET_ID], META_ISIN);
            assertSetsOnlyField(token, field, values[field], timestamp);
        }
    }

    function testSingleFieldSettersKeepEarlierSingleFieldSets() external {
        OffchainAssetReceiptVault token = newToken();
        assertSetsOnlyField(token, TICKER, "NVDX", 100);
        assertSetsOnlyField(token, NAME, "NVIDIA Holdings", 200);
        assertSetsOnlyField(token, ASSET_ID, AAPL_ISIN, 300);
        assertSetsOnlyField(token, TICKER, "NVDQ", 400);

        string[3] memory got = current(token);
        assertEq(got[TICKER], "NVDQ");
        assertEq(got[NAME], "NVIDIA Holdings");
        assertEq(got[ASSET_ID], AAPL_ISIN);
    }

    function testSingleFieldSetterNonOwnerReverts(address caller, uint256 field) external {
        vm.assume(caller != OWNER);
        field = bound(field, 0, 2);
        OffchainAssetReceiptVault token = newToken();
        string[3] memory before = current(token);
        string[3] memory values = ["NVDX", "NVIDIA Holdings", AAPL_ISIN];

        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, caller));
        vm.prank(caller, OWNER);
        setField(token, field, values[field]);

        string[3] memory got = current(token);
        for (uint256 other = 0; other < 3; other++) {
            assertEq(got[other], before[other]);
        }
        assertEq(storedTimestamp(token), 0);
    }

    /// The owner check runs before the value checks.
    function testSingleFieldSetterNonOwnerMalformedRevertsUnauthorized() external {
        OffchainAssetReceiptVault token = newToken();
        for (uint256 field = 0; field < 3; field++) {
            vm.expectRevert(
                abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, address(this))
            );
            setField(token, field, "");
        }
    }

    function assertRejected(OffchainAssetReceiptVault token, uint256 field, string memory value, bytes memory err)
        internal
    {
        string[3] memory before = current(token);
        vm.expectRevert(err);
        vm.prank(OWNER);
        setField(token, field, value);
        string[3] memory got = current(token);
        for (uint256 other = 0; other < 3; other++) {
            assertEq(got[other], before[other]);
        }
        assertEq(storedTimestamp(token), 0);
    }

    function testSetUnderlyingTickerMalformedReverts(bytes memory ticker) external {
        vm.assume(!LibSecurity.tickerWellFormed(ticker));
        assertRejected(
            newToken(), TICKER, string(ticker), abi.encodeWithSelector(MalformedUnderlyingTicker.selector, ticker)
        );
    }

    function testSetUnderlyingNameMalformedReverts(bytes memory name) external {
        vm.assume(!LibSecurity.nameWellFormed(name));
        assertRejected(newToken(), NAME, string(name), abi.encodeWithSelector(MalformedUnderlyingName.selector, name));
    }

    function testSetUnderlyingAssetIdMalformedReverts(string memory isinId) external {
        vm.assume(!LibSecurity.isinWellFormed(isinId));
        assertRejected(
            newToken(), ASSET_ID, isinId, abi.encodeWithSelector(MalformedUnderlyingAssetId.selector, isin(isinId))
        );
    }

    /// The values `OffchainAssetReceiptVaultUnderlyingTest` shows `setUnderlying` refusing.
    function testSingleFieldSettersRejectWhatSetUnderlyingRejects() external {
        OffchainAssetReceiptVault token = newToken();
        string[4] memory tickers = ["", "nvda", "NV DA", "AAAAAAAAAAAAAAAAA"];
        for (uint256 i = 0; i < tickers.length; i++) {
            assertRejected(
                token, TICKER, tickers[i], abi.encodeWithSelector(MalformedUnderlyingTicker.selector, tickers[i])
            );
        }
        string[6] memory names = [
            "",
            "NVIDIA \"Corporation\"",
            "NVIDIA\\Corporation",
            "NVIDIA\nCorporation",
            "NVIDIA (ST0x)",
            "NVIDIA Corporation (ST0x)"
        ];
        for (uint256 i = 0; i < names.length; i++) {
            assertRejected(token, NAME, names[i], abi.encodeWithSelector(MalformedUnderlyingName.selector, names[i]));
        }
        string[3] memory isins = ["", "US67066G1041", "us67066g1040"];
        for (uint256 i = 0; i < isins.length; i++) {
            assertRejected(
                token, ASSET_ID, isins[i], abi.encodeWithSelector(MalformedUnderlyingAssetId.selector, isin(isins[i]))
            );
        }
    }

    function testSetUnderlyingTickerLengthBoundary() external {
        OffchainAssetReceiptVault token = newToken();
        assertRejected(
            token,
            TICKER,
            "ABCDEFGHIJKLMNOPQ",
            abi.encodeWithSelector(MalformedUnderlyingTicker.selector, "ABCDEFGHIJKLMNOPQ")
        );
        assertSetsOnlyField(token, TICKER, "ABCDEFGHIJKLMNOP", 100);
    }

    /// The kept ASSET_ID is checked like a new one, so a token whose `assetId()`
    /// is "" refuses a ticker or name set.
    function testSetUnderlyingTickerAndNameWithEmptyAssetIdRevert() external {
        OffchainAssetReceiptVault token = deploy(config(), 0);
        vm.store(
            address(token),
            UNDERLYING_STORAGE_LOCATION,
            bytes32(0x4e56444100000000000000000000000000000000000000000000000000000008)
        );
        vm.store(
            address(token),
            bytes32(uint256(UNDERLYING_STORAGE_LOCATION) + 1),
            bytes32(0x4e5649444941000000000000000000000000000000000000000000000000000c)
        );
        vm.store(address(token), bytes32(uint256(UNDERLYING_STORAGE_LOCATION) + 4), bytes32(uint256(100)));
        string[3] memory before = current(token);
        assertEq(before[TICKER], "NVDA");
        assertEq(before[NAME], "NVIDIA");
        assertEq(before[ASSET_ID], "");

        vm.expectRevert(
            abi.encodeWithSelector(MalformedUnderlyingAssetId.selector, AssetId({kind: bytes32(0), id: ""}))
        );
        vm.prank(OWNER);
        IUnderlyingV2(address(token)).setUnderlyingTicker("NVDX");

        vm.expectRevert(
            abi.encodeWithSelector(MalformedUnderlyingAssetId.selector, AssetId({kind: bytes32(0), id: ""}))
        );
        vm.prank(OWNER);
        IUnderlyingV2(address(token)).setUnderlyingName("NVIDIA Holdings");

        string[3] memory got = current(token);
        for (uint256 other = 0; other < 3; other++) {
            assertEq(got[other], before[other]);
        }
        assertEq(storedTimestamp(token), 100);
    }
}
