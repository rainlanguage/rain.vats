// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {LibERC7201} from "test/lib/LibERC7201.sol";
import {Test} from "forge-std-1.17.0/src/Test.sol";
import {UNDERLYING_ASSET_STORAGE_LOCATION, LibUnderlyingAsset} from "src/lib/LibUnderlyingAsset.sol";

contract LibUnderlyingAssetERC7201Test is Test {
    function testUnderlyingAssetSlotConstantMatchesDerivation() external pure {
        assertEq(UNDERLYING_ASSET_STORAGE_LOCATION, LibERC7201.idForString("rain.storage.vats.underlying-asset.1"));
    }

    function testGetStorageIsRootedAtUnderlyingAssetStorageLocation() external pure {
        LibUnderlyingAsset.UnderlyingAssetStorage storage s = LibUnderlyingAsset.getStorage();
        bytes32 slot;
        assembly ("memory-safe") {
            slot := s.slot
        }
        assertEq(slot, UNDERLYING_ASSET_STORAGE_LOCATION);
    }
}
