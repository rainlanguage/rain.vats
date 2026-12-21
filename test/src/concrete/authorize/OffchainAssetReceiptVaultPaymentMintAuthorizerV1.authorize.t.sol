// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {OffchainAssetReceiptVaultAuthorizerV1Test} from "test/abstract/OffchainAssetReceiptVaultAuthorizerV1Test.sol";
import {Strings} from "@openzeppelin-contracts-5.7.0/utils/Strings.sol";
import {
    OffchainAssetReceiptVaultPaymentMintAuthorizerV1,
    OffchainAssetReceiptVaultPaymentMintAuthorizerV1Config,
    Unauthorized
} from "src/concrete/authorize/OffchainAssetReceiptVaultPaymentMintAuthorizerV1.sol";
import {
    CERTIFY,
    DEPOSIT,
    DEPOSIT_ADMIN,
    WITHDRAW_ADMIN,
    WITHDRAW
} from "src/concrete/authorize/OffchainAssetReceiptVaultAuthorizerV1.sol";
import {TestCloneFactory} from "rain-factory-0.2.40/src/test/TestCloneFactory.sol";
import {IERC20Metadata} from "@openzeppelin-contracts-5.7.0/token/ERC20/extensions/IERC20Metadata.sol";
import {VerifyAlwaysApproved} from "rain-verify-interface-0.1.0/src/concrete/VerifyAlwaysApproved.sol";
import {IAccessControl} from "@openzeppelin-contracts-5.7.0/access/IAccessControl.sol";

contract OffchainAssetReceiptVaultPaymentMintAuthorizerV1IERC165Test is OffchainAssetReceiptVaultAuthorizerV1Test {
    using Strings for address;

    address internal constant PAYMENT_TOKEN = address(uint160(uint256(keccak256("payment-token"))));

    function newAuthorizer(
        address receiptVault,
        address owner,
        address paymentToken,
        uint8 paymentTokenDecimals,
        uint256 maxSharesSupply
    ) internal returns (OffchainAssetReceiptVaultPaymentMintAuthorizerV1) {
        OffchainAssetReceiptVaultPaymentMintAuthorizerV1 implementation =
            new OffchainAssetReceiptVaultPaymentMintAuthorizerV1();
        TestCloneFactory factory = new TestCloneFactory();
        bytes memory initData = abi.encode(
            OffchainAssetReceiptVaultPaymentMintAuthorizerV1Config({
                receiptVault: receiptVault,
                verify: address(new VerifyAlwaysApproved()),
                owner: owner,
                paymentToken: paymentToken,
                maxSharesSupply: maxSharesSupply
            })
        );
        vm.mockCall(
            paymentToken, abi.encodeWithSelector(IERC20Metadata.decimals.selector), abi.encode(paymentTokenDecimals)
        );
        return OffchainAssetReceiptVaultPaymentMintAuthorizerV1(
            factory.cloneDeterministic(address(implementation), initData, bytes32(0))
        );
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1UnauthorizedCaller(
        address receiptVault,
        address owner,
        address paymentToken,
        uint8 paymentTokenDecimals,
        uint256 maxSharesSupply,
        address user,
        bytes32 permission,
        bytes calldata data,
        address caller
    ) external {
        vm.assume(receiptVault != address(0));
        vm.assume(owner != address(0));
        // `newAuthorizer` calls `decimals()` on the payment token, so it must
        // not be the forge cheatcode address or a precompile. Upper half of the
        // address space excludes both, matching the sibling tests below.
        assumeAddressIsNot(paymentToken, AddressType.ZeroAddress, AddressType.Precompile, AddressType.ForgeAddress);
        vm.assume(paymentToken.code.length == 0);
        vm.assume(maxSharesSupply > 0);
        vm.assume(caller != receiptVault);
        assumeAddressIsNot(caller, AddressType.ZeroAddress, AddressType.Precompile, AddressType.ForgeAddress);
        vm.assume(caller.code.length == 0);
        OffchainAssetReceiptVaultPaymentMintAuthorizerV1 authorizer =
            newAuthorizer(receiptVault, owner, paymentToken, paymentTokenDecimals, maxSharesSupply);

        vm.expectRevert(abi.encodeWithSelector(Unauthorized.selector, user, permission, data));
        vm.prank(caller);
        authorizer.authorize(user, permission, data);
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1AuthorizeUnauthorized(
        address receiptVault,
        address owner,
        address paymentToken,
        uint8 paymentTokenDecimals,
        uint256 maxSharesSupply,
        address sender,
        address user,
        bytes32 permission,
        bytes memory data
    ) external {
        vm.assume(owner != address(0));
        vm.assume(receiptVault != address(0));
        assumeAddressIsNot(paymentToken, AddressType.ZeroAddress, AddressType.Precompile, AddressType.ForgeAddress);
        vm.assume(paymentToken.code.length == 0);
        vm.assume(maxSharesSupply > 0);
        assumeAddressIsNot(sender, AddressType.ZeroAddress, AddressType.Precompile, AddressType.ForgeAddress);
        vm.assume(sender.code.length == 0);
        // The first check in `authorize` only reverts when sender is NOT the
        // receipt vault. With sender == receiptVault the call falls into the
        // DEPOSIT / TRANSFER_* branches; an empty `data` then trips
        // `abi.decode` and reverts without the Unauthorized error selector,
        // which fails the test's `expectRevert(Unauthorized.selector)`.
        vm.assume(sender != receiptVault);
        checkDefaultOffchainAssetReceiptVaultAuthorizerV1AuthorizeUnauthorized(
            newAuthorizer(receiptVault, owner, paymentToken, paymentTokenDecimals, maxSharesSupply),
            sender,
            user,
            permission,
            data
        );
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1RolesAuthorized(
        address receiptVault,
        address owner,
        address paymentToken,
        uint8 paymentTokenDecimals,
        uint256 maxSharesSupply,
        address user,
        bytes memory data
    ) external {
        vm.assume(owner != address(0));
        vm.assume(receiptVault != address(0));
        assumeAddressIsNot(paymentToken, AddressType.ZeroAddress, AddressType.Precompile, AddressType.ForgeAddress);
        vm.assume(paymentToken.code.length == 0);
        vm.assume(maxSharesSupply > 0);
        OffchainAssetReceiptVaultPaymentMintAuthorizerV1 authorizer =
            newAuthorizer(receiptVault, owner, paymentToken, paymentTokenDecimals, maxSharesSupply);
        bytes32[] memory roles = new bytes32[](1);
        roles[0] = CERTIFY;
        checkRolesAuthorized(authorizer, owner, receiptVault, user, data, roles);
    }

    function newDefaultAuthorizer(address receiptVault, address owner)
        internal
        returns (OffchainAssetReceiptVaultPaymentMintAuthorizerV1)
    {
        vm.assume(receiptVault != address(0));
        vm.assume(owner != address(0));
        return newAuthorizer(receiptVault, owner, PAYMENT_TOKEN, 18, type(uint256).max);
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1ConfiscateRolesAuthorized(
        address receiptVault,
        address owner,
        address user,
        address confiscatee,
        uint256 id,
        uint256 actualAmount,
        bytes memory data
    ) external {
        checkRestrictedConfiscateeNeedsRole(
            newDefaultAuthorizer(receiptVault, owner), owner, receiptVault, user, confiscatee, id, 1, actualAmount, data
        );
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1ConfiscateeNotRestricted(
        address receiptVault,
        address owner,
        address confiscator,
        address confiscatee,
        uint256 id,
        uint256 actualAmount,
        bytes memory data
    ) external {
        checkConfiscateeNotRestricted(
            newDefaultAuthorizer(receiptVault, owner),
            owner,
            receiptVault,
            confiscator,
            confiscatee,
            id,
            1,
            actualAmount,
            data
        );
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1TransferRestricted(
        address receiptVault,
        address owner,
        address user,
        address from,
        address to,
        bool restrictFrom,
        uint256[] memory ids,
        bool isCertificationExpired
    ) external {
        checkTransferRestricted(
            newDefaultAuthorizer(receiptVault, owner),
            owner,
            receiptVault,
            user,
            restrictFrom ? from : to,
            from,
            to,
            ids,
            ids,
            isCertificationExpired
        );
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1ConfiscationTransfer(
        address receiptVault,
        address owner,
        address confiscator,
        address confiscatee,
        address other,
        uint256[] memory ids,
        bool isCertificationExpired
    ) external {
        vm.assume(confiscator != confiscatee);
        vm.assume(other != confiscator);
        checkConfiscationTransfer(
            newDefaultAuthorizer(receiptVault, owner),
            owner,
            receiptVault,
            confiscator,
            confiscatee,
            other,
            ids,
            ids,
            isCertificationExpired
        );
    }

    /// `DEPOSIT` and `WITHDRAW` cannot be granted here, so no restricted account
    /// is exempt from the restriction on mint or burn.
    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1RestrictedMintBurn(
        address receiptVault,
        address owner,
        address user,
        address account,
        uint256[] memory ids,
        bool isCertificationExpired
    ) external {
        vm.assume(account != address(0));
        checkRestrictedMintBurnWithoutRole(
            newDefaultAuthorizer(receiptVault, owner),
            owner,
            receiptVault,
            user,
            account,
            ids,
            ids,
            isCertificationExpired
        );
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1AuthorizeTransferSharesCertifyNotExpired(
        address receiptVault,
        address owner,
        address paymentToken,
        uint8 paymentTokenDecimals,
        uint256 maxSharesSupply,
        address user,
        address from,
        address to,
        uint256 amount
    ) external {
        vm.assume(owner != address(0));
        vm.assume(receiptVault != address(0));
        assumeAddressIsNot(paymentToken, AddressType.ZeroAddress, AddressType.Precompile, AddressType.ForgeAddress);
        vm.assume(paymentToken.code.length == 0);
        vm.assume(maxSharesSupply > 0);
        vm.assume(user != address(0));
        vm.assume(from != address(0));
        vm.assume(to != address(0));
        OffchainAssetReceiptVaultPaymentMintAuthorizerV1 authorizer =
            newAuthorizer(receiptVault, owner, paymentToken, paymentTokenDecimals, maxSharesSupply);
        checkAuthorizeTransferSharesCertifyNotExpired(authorizer, receiptVault, user, from, to, amount);
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1AuthorizeTransferReceiptCertifyNotExpired(
        address receiptVault,
        address owner,
        address paymentToken,
        uint8 paymentTokenDecimals,
        uint256 maxSharesSupply,
        address user,
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory amounts
    ) external {
        vm.assume(owner != address(0));
        vm.assume(receiptVault != address(0));
        assumeAddressIsNot(paymentToken, AddressType.ZeroAddress, AddressType.Precompile, AddressType.ForgeAddress);
        vm.assume(paymentToken.code.length == 0);
        vm.assume(maxSharesSupply > 0);
        vm.assume(user != address(0));
        vm.assume(from != address(0));
        vm.assume(to != address(0));
        OffchainAssetReceiptVaultPaymentMintAuthorizerV1 authorizer =
            newAuthorizer(receiptVault, owner, paymentToken, paymentTokenDecimals, maxSharesSupply);
        checkAuthorizeTransferReceiptCertifyNotExpired(authorizer, receiptVault, user, from, to, ids, amounts);
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1AuthorizeTransferSharesCertifyExpired(
        address receiptVault,
        address owner,
        address paymentToken,
        uint8 paymentTokenDecimals,
        uint256 maxSharesSupply,
        address user,
        address from,
        address to,
        uint256 amount
    ) external {
        vm.assume(owner != address(0));
        vm.assume(receiptVault != address(0));
        assumeAddressIsNot(paymentToken, AddressType.ZeroAddress, AddressType.Precompile, AddressType.ForgeAddress);
        vm.assume(paymentToken.code.length == 0);
        vm.assume(maxSharesSupply > 0);
        vm.assume(user != address(0));
        vm.assume(from != address(0));
        vm.assume(to != address(0));
        OffchainAssetReceiptVaultPaymentMintAuthorizerV1 authorizer =
            newAuthorizer(receiptVault, owner, paymentToken, paymentTokenDecimals, maxSharesSupply);
        checkAuthorizeTransferSharesCertifyExpired(authorizer, receiptVault, user, from, to, amount);
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1AuthorizeTransferReceiptCertifyExpired(
        address receiptVault,
        address owner,
        address paymentToken,
        uint8 paymentTokenDecimals,
        uint256 maxSharesSupply,
        address user,
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory amounts
    ) external {
        vm.assume(owner != address(0));
        vm.assume(receiptVault != address(0));
        assumeAddressIsNot(paymentToken, AddressType.ZeroAddress, AddressType.Precompile, AddressType.ForgeAddress);
        vm.assume(paymentToken.code.length == 0);
        vm.assume(maxSharesSupply > 0);
        vm.assume(user != address(0));
        vm.assume(from != address(0));
        vm.assume(to != address(0));
        OffchainAssetReceiptVaultPaymentMintAuthorizerV1 authorizer =
            newAuthorizer(receiptVault, owner, paymentToken, paymentTokenDecimals, maxSharesSupply);
        checkAuthorizeTransferReceiptCertifyExpired(authorizer, receiptVault, user, from, to, ids, amounts);
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1AdminCannotGrantDeposit(
        address receiptVault,
        address owner,
        address paymentToken,
        uint8 paymentTokenDecimals,
        uint256 maxSharesSupply,
        address user
    ) external {
        vm.assume(owner != address(0));
        vm.assume(receiptVault != address(0));
        assumeAddressIsNot(paymentToken, AddressType.ZeroAddress, AddressType.Precompile, AddressType.ForgeAddress);
        vm.assume(paymentToken.code.length == 0);
        vm.assume(maxSharesSupply > 0);
        OffchainAssetReceiptVaultPaymentMintAuthorizerV1 authorizer =
            newAuthorizer(receiptVault, owner, paymentToken, paymentTokenDecimals, maxSharesSupply);

        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, owner, DEPOSIT_ADMIN, "")
        );
        authorizer.grantRole(DEPOSIT, user);
    }

    function testOffchainAssetReceiptVaultPaymentMintAuthorizerV1AdminCannotGrantWithdraw(
        address receiptVault,
        address owner,
        address paymentToken,
        uint8 paymentTokenDecimals,
        uint256 maxSharesSupply,
        address user
    ) external {
        vm.assume(owner != address(0));
        vm.assume(receiptVault != address(0));
        assumeAddressIsNot(paymentToken, AddressType.ZeroAddress, AddressType.Precompile, AddressType.ForgeAddress);
        vm.assume(paymentToken.code.length == 0);
        vm.assume(maxSharesSupply > 0);
        OffchainAssetReceiptVaultPaymentMintAuthorizerV1 authorizer =
            newAuthorizer(receiptVault, owner, paymentToken, paymentTokenDecimals, maxSharesSupply);

        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, owner, WITHDRAW_ADMIN, "")
        );
        authorizer.grantRole(WITHDRAW, user);
    }
}
