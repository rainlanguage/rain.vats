// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVaultAuthorizerV1Test} from "test/abstract/OffchainAssetReceiptVaultAuthorizerV1Test.sol";
import {
    OffchainAssetReceiptVaultPaymentMintAuthorizerV1,
    OffchainAssetReceiptVaultPaymentMintAuthorizerV1Config
} from "src/concrete/authorize/OffchainAssetReceiptVaultPaymentMintAuthorizerV1.sol";
import {TestCloneFactory} from "rain-factory-0.2.40/src/test/TestCloneFactory.sol";
import {IERC20Metadata} from "@openzeppelin-contracts-5.7.0/token/ERC20/extensions/IERC20Metadata.sol";
import {VerifyAlwaysApproved} from "rain-verify-interface-0.1.0/src/concrete/VerifyAlwaysApproved.sol";

contract OffchainAssetReceiptVaultPaymentMintAuthorizerV1SetTransferRestrictedTest is
    OffchainAssetReceiptVaultAuthorizerV1Test
{
    address internal constant PAYMENT_TOKEN = address(uint160(uint256(keccak256("payment-token"))));

    function newAuthorizer(address receiptVault, address owner)
        internal
        returns (OffchainAssetReceiptVaultPaymentMintAuthorizerV1)
    {
        vm.assume(receiptVault != address(0));
        vm.assume(owner != address(0));
        vm.mockCall(PAYMENT_TOKEN, abi.encodeWithSelector(IERC20Metadata.decimals.selector), abi.encode(uint8(18)));
        return OffchainAssetReceiptVaultPaymentMintAuthorizerV1(
            new TestCloneFactory()
                .cloneDeterministic(
                    address(new OffchainAssetReceiptVaultPaymentMintAuthorizerV1()),
                    abi.encode(
                        OffchainAssetReceiptVaultPaymentMintAuthorizerV1Config({
                            receiptVault: receiptVault,
                            verify: address(new VerifyAlwaysApproved()),
                            owner: owner,
                            paymentToken: PAYMENT_TOKEN,
                            maxSharesSupply: type(uint256).max
                        })
                    ),
                    bytes32(0)
                )
        );
    }

    function testPaymentMintSetTransferRestrictedOnlyRestrictTransfer(
        address receiptVault,
        address owner,
        address restrictor,
        address account
    ) external {
        checkSetTransferRestricted(newAuthorizer(receiptVault, owner), owner, restrictor, account);
    }

    function testPaymentMintRestrictTransferAdministeredByRestrictTransferAdmin(
        address receiptVault,
        address owner,
        address account
    ) external {
        checkRestrictTransferRoleAdmin(newAuthorizer(receiptVault, owner), owner, account);
    }
}
