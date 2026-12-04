// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity ^0.8.25;

import {
    CMASK_ASCII,
    CMASK_BACKSLASH,
    CMASK_FULL_STOP,
    CMASK_NUMERIC_0_9,
    CMASK_PRINTABLE,
    CMASK_QUOTATION_MARK,
    CMASK_UPPER_ALPHA_A_Z
} from "rain-string-0.3.11/src/lib/parse/LibParseCMask.sol";

/// @dev ERC-7201 namespaced storage location for the underlying asset.
bytes32 constant UNDERLYING_ASSET_STORAGE_LOCATION =
    keccak256(abi.encode(uint256(keccak256("rain.storage.vats.underlying-asset.1")) - 1)) & ~bytes32(uint256(0xff));

/// @title LibUnderlyingAsset
/// @notice Storage and format checks for a vault's underlying asset.
library LibUnderlyingAsset {
    /// @custom:storage-location erc7201:rain.storage.vats.underlying-asset.1
    /// @dev Append only: lives at a fixed slot in an upgradeable vault.
    /// @param ticker The underlying ticker. Empty when unset.
    /// @param name The underlying asset's name. Empty when unset.
    /// @param isin The underlying asset's ISIN. Empty when unset.
    /// @param timestamp The `block.timestamp` of the last set. Zero when unset.
    struct UnderlyingAssetStorage {
        string ticker;
        string name;
        string isin;
        uint256 timestamp;
    }

    /// @notice Accessor for the underlying asset storage.
    /// @return The storage reference.
    function getStorage() internal pure returns (UnderlyingAssetStorage storage) {
        UnderlyingAssetStorage storage s;
        bytes32 position = UNDERLYING_ASSET_STORAGE_LOCATION;
        assembly ("memory-safe") {
            s.slot := position
        }
        return s;
    }

    /// @notice Whether every byte of `value` is in `mask`.
    function allInMask(bytes memory value, uint256 mask) private pure returns (bool) {
        for (uint256 i = 0; i < value.length; i++) {
            if ((uint256(1) << uint8(value[i])) & mask == 0) return false;
        }
        return true;
    }

    /// @notice Whether `ticker` is 1 to 16 bytes of `A-Z`, `0-9` and `.`.
    /// @param ticker The ticker.
    /// @return Whether it is well formed.
    function tickerWellFormed(bytes memory ticker) internal pure returns (bool) {
        if (ticker.length == 0 || ticker.length > 16) return false;
        return allInMask(ticker, CMASK_UPPER_ALPHA_A_Z | CMASK_NUMERIC_0_9 | CMASK_FULL_STOP);
    }

    /// @notice Whether `name` is non-empty and has no `"`, `\` or ASCII
    /// control byte.
    /// @param name The underlying name.
    /// @return Whether it is well formed.
    function nameWellFormed(bytes memory name) internal pure returns (bool) {
        if (name.length == 0) return false;
        return allInMask(name, ~((CMASK_ASCII & ~CMASK_PRINTABLE) | CMASK_QUOTATION_MARK | CMASK_BACKSLASH));
    }

    /// @notice Whether `isin` is 2 of `A-Z`, 9 of `A-Z` and `0-9`, then a
    /// digit that passes the Luhn check over the letters expanded to
    /// `A` = 10 … `Z` = 35.
    /// @param isin The ISIN.
    /// @return Whether it is well formed.
    function isinWellFormed(bytes memory isin) internal pure returns (bool) {
        if (isin.length != 12) return false;
        uint256 sum = 0;
        bool doubled = false;
        for (uint256 i = isin.length; i > 0; i--) {
            uint8 c = uint8(isin[i - 1]);
            uint256 code;
            if ((uint256(1) << c) & CMASK_NUMERIC_0_9 != 0) {
                if (i <= 2) return false;
                code = c - 0x30;
            } else if ((uint256(1) << c) & CMASK_UPPER_ALPHA_A_Z != 0) {
                if (i == isin.length) return false;
                code = c - 0x41 + 10;
            } else {
                return false;
            }
            do {
                uint256 digit = code % 10;
                code /= 10;
                if (doubled) {
                    digit *= 2;
                    if (digit > 9) digit -= 9;
                }
                sum += digit;
                doubled = !doubled;
            } while (code > 0);
        }
        return sum % 10 == 0;
    }
}
