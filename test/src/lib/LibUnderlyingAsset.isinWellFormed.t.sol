// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {Test} from "forge-std-1.17.0/src/Test.sol";
import {LibUnderlyingAsset} from "src/lib/LibUnderlyingAsset.sol";

contract LibUnderlyingAssetIsinWellFormedTest is Test {
    bytes internal constant LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
    bytes internal constant ALPHANUMERIC = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789";

    /// ISO 6166 check digit: letters expand to their two digit values
    /// (`A` = 10 … `Z` = 35), then Luhn over the digit string with the check
    /// digit appended on the right.
    function checkDigit(bytes memory body) internal pure returns (bytes1) {
        bytes memory digits = "";
        for (uint256 i = 0; i < body.length; i++) {
            uint8 c = uint8(body[i]);
            if (c >= 0x30 && c <= 0x39) {
                digits = bytes.concat(digits, bytes1(c));
            } else {
                uint8 value = c - 0x41 + 10;
                digits = bytes.concat(digits, bytes1(0x30 + value / 10), bytes1(0x30 + value % 10));
            }
        }
        uint256 sum = 0;
        for (uint256 k = 0; k < digits.length; k++) {
            uint256 d = uint8(digits[digits.length - 1 - k]) - 0x30;
            if (k % 2 == 0) {
                d *= 2;
                if (d > 9) d -= 9;
            }
            sum += d;
        }
        return bytes1(uint8(0x30 + (10 - sum % 10) % 10));
    }

    function bodyFromSeed(bytes32 seed) internal pure returns (bytes memory) {
        bytes memory body = new bytes(11);
        for (uint256 i = 0; i < 11; i++) {
            uint8 s = uint8(seed[i]);
            body[i] = i < 2 ? LETTERS[s % LETTERS.length] : ALPHANUMERIC[s % ALPHANUMERIC.length];
        }
        return body;
    }

    function testIsinRealIsins() external pure {
        assertTrue(LibUnderlyingAsset.isinWellFormed("US0378331005"));
        assertTrue(LibUnderlyingAsset.isinWellFormed("XS0000000009"));
        assertTrue(LibUnderlyingAsset.isinWellFormed("US5949181045"));
        assertTrue(LibUnderlyingAsset.isinWellFormed("US67066G1040"));
        assertTrue(LibUnderlyingAsset.isinWellFormed("US88160R1014"));
        assertTrue(LibUnderlyingAsset.isinWellFormed("AU0000XVGZA3"));
        assertTrue(LibUnderlyingAsset.isinWellFormed("GB0002634946"));
        assertTrue(LibUnderlyingAsset.isinWellFormed("DE000BAY0017"));
    }

    function testIsinReferenceAgreesOnRealIsins() external pure {
        assertEq(checkDigit("US037833100"), "5");
        assertEq(checkDigit("XS000000000"), "9");
        assertEq(checkDigit("AU0000XVGZA"), "3");
        assertEq(checkDigit("US67066G104"), "0");
    }

    function testIsinBadChecksum() external pure {
        assertFalse(LibUnderlyingAsset.isinWellFormed("US0378331006"));
        assertFalse(LibUnderlyingAsset.isinWellFormed("US0378331000"));
        assertFalse(LibUnderlyingAsset.isinWellFormed("XS0000000008"));
        assertFalse(LibUnderlyingAsset.isinWellFormed("AU0000XVGZA4"));
        // Transposed body digits.
        assertFalse(LibUnderlyingAsset.isinWellFormed("US0378313005"));
    }

    function testIsinWrongLength() external pure {
        assertFalse(LibUnderlyingAsset.isinWellFormed(""));
        assertFalse(LibUnderlyingAsset.isinWellFormed("US037833100"));
        assertFalse(LibUnderlyingAsset.isinWellFormed("US03783310050"));
        assertFalse(LibUnderlyingAsset.isinWellFormed("XUS0378331005"));
    }

    function testIsinDigitInCountryCode() external pure {
        bytes memory body = "1S037833100";
        assertFalse(LibUnderlyingAsset.isinWellFormed(bytes.concat(body, checkDigit(body))));
        body = "U1037833100";
        assertFalse(LibUnderlyingAsset.isinWellFormed(bytes.concat(body, checkDigit(body))));
        body = "00037833100";
        assertFalse(LibUnderlyingAsset.isinWellFormed(bytes.concat(body, checkDigit(body))));
    }

    function testIsinLetterInCheckDigit() external pure {
        for (uint256 i = 0; i < LETTERS.length; i++) {
            assertFalse(LibUnderlyingAsset.isinWellFormed(bytes.concat("US037833100", LETTERS[i])));
        }
    }

    function testIsinRefusedBytes() external pure {
        assertFalse(LibUnderlyingAsset.isinWellFormed("us0378331005"));
        assertFalse(LibUnderlyingAsset.isinWellFormed("US03783310-5"));
        assertFalse(LibUnderlyingAsset.isinWellFormed("US037833100 "));
        assertFalse(LibUnderlyingAsset.isinWellFormed("US 378331005"));
    }

    function testIsinExactlyOneCheckDigit(bytes32 seed) external pure {
        bytes memory body = bodyFromSeed(seed);
        bytes1 expected = checkDigit(body);
        for (uint8 d = 0x30; d <= 0x39; d++) {
            assertEq(LibUnderlyingAsset.isinWellFormed(bytes.concat(body, bytes1(d))), bytes1(d) == expected);
        }
    }

    function testIsinDigitInCountryCodeFuzz(bytes32 seed, uint8 position, uint8 digit) external pure {
        bytes memory body = bodyFromSeed(seed);
        body[position % 2] = bytes1(0x30 + digit % 10);
        for (uint8 d = 0x30; d <= 0x39; d++) {
            assertFalse(LibUnderlyingAsset.isinWellFormed(bytes.concat(body, bytes1(d))));
        }
    }

    function testIsinRefusedByteAnywhere(bytes32 seed, uint8 position, bytes1 refused) external pure {
        vm.assume(!((refused >= "A" && refused <= "Z") || (refused >= "0" && refused <= "9")));
        bytes memory isin = bytes.concat(bodyFromSeed(seed), "0");
        isin[11] = checkDigit(bodyFromSeed(seed));
        assertTrue(LibUnderlyingAsset.isinWellFormed(isin));
        isin[position % 12] = refused;
        assertFalse(LibUnderlyingAsset.isinWellFormed(isin));
    }

    function testIsinWrongLengthFuzz(bytes memory isin) external pure {
        vm.assume(isin.length != 12);
        assertFalse(LibUnderlyingAsset.isinWellFormed(isin));
    }
}
