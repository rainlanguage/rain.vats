// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2026 S01 Issuer GmbH
pragma solidity ^0.8.25;

import {AssetId} from "../interface/IOffchainAssetReceiptVaultV1.sol";

error MalformedAssetId(AssetId assetId);

error MalformedListingTicker(string listingTicker);

error MalformedListingName(string listingName);
