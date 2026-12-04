// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity ^0.8.25;

/// Thrown when an underlying ticker fails `LibUnderlyingAsset.tickerWellFormed`.
error MalformedUnderlyingTicker(string ticker);

/// Thrown when an underlying name fails `LibUnderlyingAsset.nameWellFormed`.
error MalformedUnderlyingName(string name);

/// Thrown when an underlying ISIN fails `LibUnderlyingAsset.isinWellFormed`.
error MalformedUnderlyingIsin(string isin);
