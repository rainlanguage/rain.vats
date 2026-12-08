// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {Test} from "forge-std-1.17.0/src/Test.sol";
import {
    LibOffchainAssetReceiptVaultInitialAdmin,
    NonCanonicalInitialAdmin
} from "../../../src/lib/LibOffchainAssetReceiptVaultInitialAdmin.sol";

contract LibOffchainAssetReceiptVaultInitialAdminDecodeCanonicalTest is Test {
    function decodeCanonicalExternal(address authority, bytes32 name, bytes memory value)
        external
        pure
        returns (address)
    {
        return LibOffchainAssetReceiptVaultInitialAdmin.decodeCanonical(authority, name, value);
    }

    function testDecodeCanonicalRoundTrip(address authority, bytes32 name, address admin) external view {
        assertEq(this.decodeCanonicalExternal(authority, name, abi.encode(admin)), admin);
    }

    function testDecodeCanonicalWrongLength(address authority, bytes32 name, bytes memory value) external {
        vm.assume(value.length != 0x20);
        vm.expectRevert(abi.encodeWithSelector(NonCanonicalInitialAdmin.selector, authority, name));
        this.decodeCanonicalExternal(authority, name, value);
    }

    function testDecodeCanonicalDirtyAddressBits(address authority, bytes32 name, address admin, uint96 dirt) external {
        vm.assume(dirt != 0);
        vm.expectRevert(abi.encodeWithSelector(NonCanonicalInitialAdmin.selector, authority, name));
        this.decodeCanonicalExternal(authority, name, abi.encode(uint256(uint160(admin)) | (uint256(dirt) << 160)));
    }
}
