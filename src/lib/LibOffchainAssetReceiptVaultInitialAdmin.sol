// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity ^0.8.25;

/// Thrown when the initial admin binding is not the canonical ABI encoding of
/// an address.
/// @param authority The authority the binding was resolved under.
/// @param name The name the binding was resolved from.
error NonCanonicalInitialAdmin(address authority, bytes32 name);

/// @dev The `ConfigRegistry` value type the initial admin is bound as.
bytes32 constant INITIAL_ADMIN_VALUE_TYPE_HASH = keccak256("address");

/// @title LibOffchainAssetReceiptVaultInitialAdmin
/// @notice Decodes an authorizer's initial admin binding, accepting only its
/// canonical encoding, so a binder can run the same check before `registerV1`
/// that the authorizer runs at `initialize`.
library LibOffchainAssetReceiptVaultInitialAdmin {
    /// @param authority The authority the binding is under. Only reported in
    /// the revert.
    /// @param name The name the binding is under. Only reported in the revert.
    /// @param value The bound value.
    /// @return The initial admin.
    function decodeCanonical(address authority, bytes32 name, bytes memory value) internal pure returns (address) {
        if (value.length != 0x20) {
            revert NonCanonicalInitialAdmin(authority, name);
        }
        if (abi.decode(value, (uint256)) >> 160 != 0) {
            revert NonCanonicalInitialAdmin(authority, name);
        }
        return abi.decode(value, (address));
    }
}
