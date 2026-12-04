// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {Test} from "forge-std-1.17.0/src/Test.sol";
import {LibUnderlyingAsset} from "src/lib/LibUnderlyingAsset.sol";

contract LibUnderlyingAssetNameWellFormedTest is Test {
    function refused(bytes1 b) internal pure returns (bool) {
        return uint8(b) < 0x20 || uint8(b) == 0x7F || b == "\"" || b == "\\";
    }

    function testNameRealNames() external pure {
        assertTrue(LibUnderlyingAsset.nameWellFormed("NVIDIA Corporation"));
        assertTrue(LibUnderlyingAsset.nameWellFormed("Berkshire Hathaway Inc. Class B"));
        assertTrue(LibUnderlyingAsset.nameWellFormed("AT&T Inc."));
        assertTrue(LibUnderlyingAsset.nameWellFormed("L'Oreal S.A. (ADR) {x} [y] ~!@#$%^*_+=|<>?/`"));
        assertTrue(LibUnderlyingAsset.nameWellFormed(unicode"Nestlé S.A."));
        assertTrue(LibUnderlyingAsset.nameWellFormed(unicode"トヨタ自動車"));
        assertTrue(LibUnderlyingAsset.nameWellFormed(" "));
    }

    function testNameEmpty() external pure {
        assertFalse(LibUnderlyingAsset.nameWellFormed(""));
    }

    function testNameRefusedBytes() external pure {
        assertFalse(LibUnderlyingAsset.nameWellFormed("Acme \"Quoted\" Inc"));
        assertFalse(LibUnderlyingAsset.nameWellFormed("Acme\\Inc"));
        assertFalse(LibUnderlyingAsset.nameWellFormed("Acme\nInc"));
        assertFalse(LibUnderlyingAsset.nameWellFormed("Acme\tInc"));
        assertFalse(LibUnderlyingAsset.nameWellFormed(hex"00"));
        assertFalse(LibUnderlyingAsset.nameWellFormed(hex"1f"));
        assertFalse(LibUnderlyingAsset.nameWellFormed(hex"7f"));
    }

    function testNameEveryByte() external pure {
        for (uint8 b = 0;; b++) {
            bytes memory name = new bytes(1);
            name[0] = bytes1(b);
            assertEq(LibUnderlyingAsset.nameWellFormed(name), !refused(bytes1(b)));
            if (b == 0xFF) break;
        }
    }

    function testNameMatchesDefinition(bytes memory name) external pure {
        bool expected = name.length > 0;
        for (uint256 i = 0; expected && i < name.length; i++) {
            expected = !refused(name[i]);
        }
        assertEq(LibUnderlyingAsset.nameWellFormed(name), expected);
    }

    function testNameOneRefusedByte(bytes memory name, uint256 index, uint8 which) external pure {
        vm.assume(name.length > 0);
        for (uint256 i = 0; i < name.length; i++) {
            if (refused(name[i])) name[i] = "a";
        }
        assertTrue(LibUnderlyingAsset.nameWellFormed(name));
        bytes1[4] memory refusedBytes = [bytes1(0x00), bytes1(0x7F), bytes1(0x22), bytes1(0x5C)];
        name[bound(index, 0, name.length - 1)] = refusedBytes[which % 4];
        assertFalse(LibUnderlyingAsset.nameWellFormed(name));
    }
}
