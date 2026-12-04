// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {Test} from "forge-std-1.17.0/src/Test.sol";
import {LibUnderlyingAsset} from "src/lib/LibUnderlyingAsset.sol";

contract LibUnderlyingAssetTickerWellFormedTest is Test {
    bytes internal constant TICKER_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.";

    function tickerByte(bytes1 b) internal pure returns (bool) {
        return (b >= "A" && b <= "Z") || (b >= "0" && b <= "9") || b == ".";
    }

    function tickerFromSeed(bytes memory seed, uint256 length) internal pure returns (bytes memory) {
        bytes memory ticker = new bytes(length);
        for (uint256 i = 0; i < length; i++) {
            ticker[i] = TICKER_ALPHABET[uint8(seed[i % seed.length]) % TICKER_ALPHABET.length];
        }
        return ticker;
    }

    function testTickerRealTickers() external pure {
        assertTrue(LibUnderlyingAsset.tickerWellFormed("NVDA"));
        assertTrue(LibUnderlyingAsset.tickerWellFormed("BRK.B"));
        assertTrue(LibUnderlyingAsset.tickerWellFormed("A"));
        assertTrue(LibUnderlyingAsset.tickerWellFormed("7203"));
        assertTrue(LibUnderlyingAsset.tickerWellFormed("ABCDEFGHIJKLMNOP"));
        assertTrue(LibUnderlyingAsset.tickerWellFormed("0123456789.Z.A.."));
    }

    function testTickerEmpty() external pure {
        assertFalse(LibUnderlyingAsset.tickerWellFormed(""));
    }

    function testTickerSeventeenBytes() external pure {
        assertFalse(LibUnderlyingAsset.tickerWellFormed("ABCDEFGHIJKLMNOPQ"));
    }

    function testTickerRefusedBytes() external pure {
        assertFalse(LibUnderlyingAsset.tickerWellFormed("nvda"));
        assertFalse(LibUnderlyingAsset.tickerWellFormed("BRK-B"));
        assertFalse(LibUnderlyingAsset.tickerWellFormed("BRK B"));
        assertFalse(LibUnderlyingAsset.tickerWellFormed("@"));
        assertFalse(LibUnderlyingAsset.tickerWellFormed("["));
        assertFalse(LibUnderlyingAsset.tickerWellFormed("/"));
        assertFalse(LibUnderlyingAsset.tickerWellFormed(":"));
        assertFalse(LibUnderlyingAsset.tickerWellFormed(hex"00"));
        assertFalse(LibUnderlyingAsset.tickerWellFormed(hex"c3"));
    }

    function testTickerFromAlphabet(bytes memory seed, uint256 length) external pure {
        vm.assume(seed.length > 0);
        length = bound(length, 1, 16);
        assertTrue(LibUnderlyingAsset.tickerWellFormed(tickerFromSeed(seed, length)));
    }

    function testTickerTooLongFromAlphabet(bytes memory seed, uint256 length) external pure {
        vm.assume(seed.length > 0);
        length = bound(length, 17, 256);
        assertFalse(LibUnderlyingAsset.tickerWellFormed(tickerFromSeed(seed, length)));
    }

    function testTickerOneRefusedByte(bytes memory seed, uint256 length, uint256 index, bytes1 refused) external pure {
        vm.assume(seed.length > 0);
        vm.assume(!tickerByte(refused));
        length = bound(length, 1, 16);
        bytes memory ticker = tickerFromSeed(seed, length);
        ticker[bound(index, 0, length - 1)] = refused;
        assertFalse(LibUnderlyingAsset.tickerWellFormed(ticker));
    }

    function testTickerMatchesDefinition(bytes memory ticker) external pure {
        bool expected = ticker.length > 0 && ticker.length <= 16;
        for (uint256 i = 0; expected && i < ticker.length; i++) {
            expected = tickerByte(ticker[i]);
        }
        assertEq(LibUnderlyingAsset.tickerWellFormed(ticker), expected);
    }
}
