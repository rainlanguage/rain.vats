// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {IUnderlyingV2} from "../../src/interface/IUnderlyingV2.sol";
import {AssetId} from "../../src/interface/IOffchainAssetReceiptVaultV1.sol";

/// @dev An intermediate contract that forwards `setUnderlying`, so the vault
/// sees this contract as `msg.sender` while `tx.origin` is whoever called it.
contract UnderlyingSetForwarder {
    function forward(IUnderlyingV2 vault, string memory newTicker, string memory newName, AssetId memory newAssetId)
        external
    {
        vault.setUnderlying(newTicker, newName, newAssetId);
    }
}
