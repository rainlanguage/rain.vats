// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2026 S01 Issuer GmbH
pragma solidity =0.8.25;

import {Test} from "forge-std-1.17.0/src/Test.sol";
import {TOKEN_CONFIG_STORAGE_LOCATION} from "src/lib/LibTokenConfig.sol";

contract LibTokenConfigERC7201Test is Test {
    function testTokenConfigStorageLocationMatchesNamespace() external pure {
        bytes32 expected =
            keccak256(abi.encode(uint256(keccak256("rain.storage.token-config.1")) - 1)) & ~bytes32(uint256(0xff));
        assertEq(TOKEN_CONFIG_STORAGE_LOCATION, expected);
    }
}
