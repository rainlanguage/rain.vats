// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity ^0.8.25;

import {OffchainAssetReceiptVaultTest} from "./OffchainAssetReceiptVaultTest.sol";
import {IAuthorizeV1, Unauthorized} from "src/interface/IAuthorizeV1.sol";
import {
    OffchainAssetReceiptVaultAuthorizerV1,
    TRANSFER_SHARES,
    TRANSFER_RECEIPT,
    CONFISCATE_SHARES,
    CONFISCATE_RECEIPT,
    DEPOSIT,
    WITHDRAW,
    RESTRICT_TRANSFER,
    RESTRICT_TRANSFER_ADMIN,
    CertificationExpired,
    TransferRestricted,
    ConfiscateeNotRestricted
} from "src/concrete/authorize/OffchainAssetReceiptVaultAuthorizerV1.sol";
import {IAccessControl} from "@openzeppelin-contracts-5.7.0/access/IAccessControl.sol";
import {
    TransferSharesStateChange,
    TransferReceiptStateChange,
    ConfiscateSharesStateChange,
    ConfiscateReceiptStateChange
} from "src/abstract/OffchainAssetReceiptVault.sol";

contract OffchainAssetReceiptVaultAuthorizerV1Test is OffchainAssetReceiptVaultTest {
    function checkDefaultOffchainAssetReceiptVaultAuthorizerV1AuthorizeUnauthorized(
        IAuthorizeV1 authorizer,
        address sender,
        address user,
        bytes32 permission,
        bytes memory data
    ) internal {
        vm.assume(permission != TRANSFER_SHARES);
        vm.assume(permission != TRANSFER_RECEIPT);
        vm.assume(permission != CONFISCATE_SHARES);
        vm.assume(permission != CONFISCATE_RECEIPT);

        vm.startPrank(sender);
        vm.expectRevert(abi.encodeWithSelector(Unauthorized.selector, user, permission, data));
        authorizer.authorize(user, permission, data);
        vm.stopPrank();
    }

    function checkRolesAuthorized(
        IAuthorizeV1 authorizer,
        address admin,
        address sender,
        address user,
        bytes memory data,
        bytes32[] memory roles
    ) internal {
        for (uint256 i = 0; i < roles.length; i++) {
            vm.startPrank(sender);
            vm.assertTrue(!IAccessControl(address(authorizer)).hasRole(roles[i], user));
            vm.expectRevert(abi.encodeWithSelector(Unauthorized.selector, user, roles[i], data));
            authorizer.authorize(user, roles[i], data);
            vm.stopPrank();

            vm.startPrank(admin);
            IAccessControl(address(authorizer)).grantRole(roles[i], user);
            vm.stopPrank();

            vm.startPrank(sender);
            authorizer.authorize(user, roles[i], data);
            vm.stopPrank();
        }
    }

    function checkAuthorizeTransferSharesCertifyNotExpired(
        IAuthorizeV1 authorizer,
        address sender,
        address user,
        address from,
        address to,
        uint256 amount
    ) internal {
        vm.startPrank(sender);
        authorizer.authorize(
            user,
            TRANSFER_SHARES,
            abi.encode(TransferSharesStateChange({from: from, to: to, amount: amount, isCertificationExpired: false}))
        );
        vm.stopPrank();
    }

    function checkAuthorizeTransferReceiptCertifyNotExpired(
        IAuthorizeV1 authorizer,
        address sender,
        address user,
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory amounts
    ) internal {
        vm.startPrank(sender);
        authorizer.authorize(
            user,
            TRANSFER_RECEIPT,
            abi.encode(
                TransferReceiptStateChange({
                    from: from, to: to, ids: ids, amounts: amounts, isCertificationExpired: false
                })
            )
        );
        vm.stopPrank();
    }

    function checkAuthorizeTransferSharesCertifyExpired(
        IAuthorizeV1 authorizer,
        address sender,
        address user,
        address from,
        address to,
        uint256 amount
    ) internal {
        vm.startPrank(sender);
        vm.expectRevert(abi.encodeWithSelector(CertificationExpired.selector, from, to));
        authorizer.authorize(
            user,
            TRANSFER_SHARES,
            abi.encode(TransferSharesStateChange({from: from, to: to, amount: amount, isCertificationExpired: true}))
        );
        vm.stopPrank();
    }

    function checkAuthorizeTransferReceiptCertifyExpired(
        IAuthorizeV1 authorizer,
        address sender,
        address user,
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory amounts
    ) internal {
        vm.startPrank(sender);
        vm.expectRevert(abi.encodeWithSelector(CertificationExpired.selector, from, to));
        authorizer.authorize(
            user,
            TRANSFER_RECEIPT,
            abi.encode(
                TransferReceiptStateChange({
                    from: from, to: to, ids: ids, amounts: amounts, isCertificationExpired: true
                })
            )
        );
        vm.stopPrank();
    }

    function sharesTransferData(address from, address to, uint256 amount, bool isCertificationExpired)
        internal
        pure
        returns (bytes memory)
    {
        return abi.encode(
            TransferSharesStateChange({
                from: from, to: to, amount: amount, isCertificationExpired: isCertificationExpired
            })
        );
    }

    function receiptTransferData(
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory amounts,
        bool isCertificationExpired
    ) internal pure returns (bytes memory) {
        return abi.encode(
            TransferReceiptStateChange({
                from: from, to: to, ids: ids, amounts: amounts, isCertificationExpired: isCertificationExpired
            })
        );
    }

    function confiscateSharesData(address confiscatee, uint256 targetAmount, uint256 actualAmount, bytes memory data)
        internal
        pure
        returns (bytes memory)
    {
        return abi.encode(
            ConfiscateSharesStateChange({
                confiscatee: confiscatee, targetAmount: targetAmount, actualAmount: actualAmount, data: data
            })
        );
    }

    function confiscateReceiptData(
        address confiscatee,
        uint256 id,
        uint256 targetAmount,
        uint256 actualAmount,
        bytes memory data
    ) internal pure returns (bytes memory) {
        return abi.encode(
            ConfiscateReceiptStateChange({
                confiscatee: confiscatee, id: id, targetAmount: targetAmount, actualAmount: actualAmount, data: data
            })
        );
    }

    function setRestricted(
        OffchainAssetReceiptVaultAuthorizerV1 authorizer,
        address admin,
        address account,
        bool restricted
    ) internal {
        vm.startPrank(admin);
        authorizer.grantRole(RESTRICT_TRANSFER, admin);
        authorizer.setTransferRestricted(account, restricted);
        vm.stopPrank();
    }

    function grant(OffchainAssetReceiptVaultAuthorizerV1 authorizer, address admin, bytes32 role, address account)
        internal
    {
        vm.prank(admin);
        authorizer.grantRole(role, account);
    }

    /// `initialAdmin` holds `RESTRICT_TRANSFER_ADMIN`, which administers both
    /// `RESTRICT_TRANSFER` and itself.
    function checkRestrictTransferRoleAdmin(
        OffchainAssetReceiptVaultAuthorizerV1 authorizer,
        address initialAdmin,
        address account
    ) internal {
        assertTrue(authorizer.hasRole(RESTRICT_TRANSFER_ADMIN, initialAdmin));
        assertFalse(authorizer.hasRole(RESTRICT_TRANSFER, initialAdmin));
        assertEq(authorizer.getRoleAdmin(RESTRICT_TRANSFER), RESTRICT_TRANSFER_ADMIN);
        assertEq(authorizer.getRoleAdmin(RESTRICT_TRANSFER_ADMIN), RESTRICT_TRANSFER_ADMIN);

        vm.startPrank(initialAdmin);
        authorizer.grantRole(RESTRICT_TRANSFER, account);
        assertTrue(authorizer.hasRole(RESTRICT_TRANSFER, account));
        authorizer.revokeRole(RESTRICT_TRANSFER, account);
        assertFalse(authorizer.hasRole(RESTRICT_TRANSFER, account));
        authorizer.grantRole(RESTRICT_TRANSFER_ADMIN, account);
        assertTrue(authorizer.hasRole(RESTRICT_TRANSFER_ADMIN, account));
        vm.stopPrank();

        if (account != initialAdmin) {
            vm.prank(account);
            authorizer.revokeRole(RESTRICT_TRANSFER_ADMIN, initialAdmin);
            assertFalse(authorizer.hasRole(RESTRICT_TRANSFER_ADMIN, initialAdmin));
        }
    }

    /// Only a `RESTRICT_TRANSFER` holder can set or clear a restriction; each
    /// change emits `TransferRestrictionSet` and is read back by
    /// `isTransferRestricted`.
    function checkSetTransferRestricted(
        OffchainAssetReceiptVaultAuthorizerV1 authorizer,
        address initialAdmin,
        address restrictor,
        address account
    ) internal {
        assertFalse(authorizer.isTransferRestricted(account));

        vm.prank(restrictor);
        vm.expectRevert(
            abi.encodeWithSelector(
                IAccessControl.AccessControlUnauthorizedAccount.selector, restrictor, RESTRICT_TRANSFER
            )
        );
        authorizer.setTransferRestricted(account, true);

        grant(authorizer, initialAdmin, RESTRICT_TRANSFER, restrictor);

        vm.prank(restrictor);
        vm.expectEmit(false, false, false, true, address(authorizer));
        emit OffchainAssetReceiptVaultAuthorizerV1.TransferRestrictionSet(restrictor, account, true);
        authorizer.setTransferRestricted(account, true);
        assertTrue(authorizer.isTransferRestricted(account));

        vm.prank(restrictor);
        vm.expectEmit(false, false, false, true, address(authorizer));
        emit OffchainAssetReceiptVaultAuthorizerV1.TransferRestrictionSet(restrictor, account, false);
        authorizer.setTransferRestricted(account, false);
        assertFalse(authorizer.isTransferRestricted(account));

        vm.prank(initialAdmin);
        authorizer.revokeRole(RESTRICT_TRANSFER, restrictor);

        vm.prank(restrictor);
        vm.expectRevert(
            abi.encodeWithSelector(
                IAccessControl.AccessControlUnauthorizedAccount.selector, restrictor, RESTRICT_TRANSFER
            )
        );
        authorizer.setTransferRestricted(account, true);
        assertFalse(authorizer.isTransferRestricted(account));
    }

    /// Confiscation of an unrestricted confiscatee reverts for a confiscator,
    /// at any actual amount including zero.
    function checkConfiscateeNotRestricted(
        OffchainAssetReceiptVaultAuthorizerV1 authorizer,
        address initialAdmin,
        address sender,
        address confiscator,
        address confiscatee,
        uint256 id,
        uint256 targetAmount,
        uint256 actualAmount,
        bytes memory data
    ) internal {
        grant(authorizer, initialAdmin, CONFISCATE_SHARES, confiscator);
        grant(authorizer, initialAdmin, CONFISCATE_RECEIPT, confiscator);

        uint256[2] memory actualAmounts = [actualAmount, 0];
        for (uint256 i = 0; i < actualAmounts.length; i++) {
            vm.startPrank(sender);
            vm.expectRevert(abi.encodeWithSelector(ConfiscateeNotRestricted.selector, confiscatee));
            authorizer.authorize(
                confiscator, CONFISCATE_SHARES, confiscateSharesData(confiscatee, targetAmount, actualAmounts[i], data)
            );
            vm.expectRevert(abi.encodeWithSelector(ConfiscateeNotRestricted.selector, confiscatee));
            authorizer.authorize(
                confiscator,
                CONFISCATE_RECEIPT,
                confiscateReceiptData(confiscatee, id, targetAmount, actualAmounts[i], data)
            );
            vm.stopPrank();
        }

        setRestricted(authorizer, initialAdmin, confiscatee, true);
        vm.startPrank(sender);
        authorizer.authorize(
            confiscator, CONFISCATE_SHARES, confiscateSharesData(confiscatee, targetAmount, actualAmount, data)
        );
        authorizer.authorize(
            confiscator, CONFISCATE_RECEIPT, confiscateReceiptData(confiscatee, id, targetAmount, actualAmount, data)
        );
        vm.stopPrank();

        setRestricted(authorizer, initialAdmin, confiscatee, false);
        vm.startPrank(sender);
        vm.expectRevert(abi.encodeWithSelector(ConfiscateeNotRestricted.selector, confiscatee));
        authorizer.authorize(
            confiscator, CONFISCATE_SHARES, confiscateSharesData(confiscatee, targetAmount, actualAmount, data)
        );
        vm.expectRevert(abi.encodeWithSelector(ConfiscateeNotRestricted.selector, confiscatee));
        authorizer.authorize(
            confiscator, CONFISCATE_RECEIPT, confiscateReceiptData(confiscatee, id, targetAmount, actualAmount, data)
        );
        vm.stopPrank();
    }

    /// Confiscation of a restricted confiscatee still needs the confiscate role.
    function checkRestrictedConfiscateeNeedsRole(
        OffchainAssetReceiptVaultAuthorizerV1 authorizer,
        address initialAdmin,
        address sender,
        address user,
        address confiscatee,
        uint256 id,
        uint256 targetAmount,
        uint256 actualAmount,
        bytes memory data
    ) internal {
        setRestricted(authorizer, initialAdmin, confiscatee, true);

        bytes[2] memory datas = [
            confiscateSharesData(confiscatee, targetAmount, actualAmount, data),
            confiscateReceiptData(confiscatee, id, targetAmount, actualAmount, data)
        ];
        bytes32[2] memory roles = [CONFISCATE_SHARES, CONFISCATE_RECEIPT];
        for (uint256 i = 0; i < roles.length; i++) {
            bytes32[] memory role = new bytes32[](1);
            role[0] = roles[i];
            checkRolesAuthorized(authorizer, initialAdmin, sender, user, datas[i], role);
        }
    }

    /// A restricted `from` or `to` cannot send or receive shares or receipts,
    /// certified or not, and clearing the restriction restores the base rules.
    function checkTransferRestricted(
        OffchainAssetReceiptVaultAuthorizerV1 authorizer,
        address initialAdmin,
        address sender,
        address user,
        address restricted,
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory amounts,
        bool isCertificationExpired
    ) internal {
        setRestricted(authorizer, initialAdmin, restricted, true);

        vm.startPrank(sender);
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, from, to));
        authorizer.authorize(
            user, TRANSFER_SHARES, sharesTransferData(from, to, amounts.length, isCertificationExpired)
        );
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, from, to));
        authorizer.authorize(
            user, TRANSFER_RECEIPT, receiptTransferData(from, to, ids, amounts, isCertificationExpired)
        );
        vm.stopPrank();

        setRestricted(authorizer, initialAdmin, restricted, false);

        vm.startPrank(sender);
        if (isCertificationExpired) {
            vm.expectRevert(abi.encodeWithSelector(CertificationExpired.selector, from, to));
        }
        authorizer.authorize(
            user, TRANSFER_SHARES, sharesTransferData(from, to, amounts.length, isCertificationExpired)
        );
        if (isCertificationExpired) {
            vm.expectRevert(abi.encodeWithSelector(CertificationExpired.selector, from, to));
        }
        authorizer.authorize(
            user, TRANSFER_RECEIPT, receiptTransferData(from, to, ids, amounts, isCertificationExpired)
        );
        vm.stopPrank();
    }

    /// A confiscator taking from a restricted holder to itself passes the
    /// transfer check, certified or not. Sending the restricted holder's tokens
    /// anywhere else, or a non confiscator taking them, is restricted.
    function checkConfiscationTransfer(
        OffchainAssetReceiptVaultAuthorizerV1 authorizer,
        address initialAdmin,
        address sender,
        address confiscator,
        address confiscatee,
        address other,
        uint256[] memory ids,
        uint256[] memory amounts,
        bool isCertificationExpired
    ) internal {
        setRestricted(authorizer, initialAdmin, confiscatee, true);

        vm.startPrank(sender);
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, confiscatee, confiscator));
        authorizer.authorize(
            confiscator, TRANSFER_SHARES, sharesTransferData(confiscatee, confiscator, 1, isCertificationExpired)
        );
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, confiscatee, confiscator));
        authorizer.authorize(
            confiscator,
            TRANSFER_RECEIPT,
            receiptTransferData(confiscatee, confiscator, ids, amounts, isCertificationExpired)
        );
        vm.stopPrank();

        grant(authorizer, initialAdmin, CONFISCATE_SHARES, confiscator);

        vm.startPrank(sender);
        authorizer.authorize(
            confiscator, TRANSFER_SHARES, sharesTransferData(confiscatee, confiscator, 1, isCertificationExpired)
        );
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, confiscatee, confiscator));
        authorizer.authorize(
            confiscator,
            TRANSFER_RECEIPT,
            receiptTransferData(confiscatee, confiscator, ids, amounts, isCertificationExpired)
        );
        vm.stopPrank();

        grant(authorizer, initialAdmin, CONFISCATE_RECEIPT, confiscator);

        vm.startPrank(sender);
        authorizer.authorize(
            confiscator,
            TRANSFER_RECEIPT,
            receiptTransferData(confiscatee, confiscator, ids, amounts, isCertificationExpired)
        );
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, confiscatee, other));
        authorizer.authorize(
            confiscator, TRANSFER_SHARES, sharesTransferData(confiscatee, other, 1, isCertificationExpired)
        );
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, confiscatee, other));
        authorizer.authorize(
            confiscator, TRANSFER_RECEIPT, receiptTransferData(confiscatee, other, ids, amounts, isCertificationExpired)
        );
        vm.stopPrank();
    }

    /// Minting to or burning from a restricted account without the `DEPOSIT` or
    /// `WITHDRAW` role is restricted.
    function checkRestrictedMintBurnWithoutRole(
        OffchainAssetReceiptVaultAuthorizerV1 authorizer,
        address initialAdmin,
        address sender,
        address user,
        address account,
        uint256[] memory ids,
        uint256[] memory amounts,
        bool isCertificationExpired
    ) internal {
        setRestricted(authorizer, initialAdmin, account, true);

        vm.startPrank(sender);
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, address(0), account));
        authorizer.authorize(user, TRANSFER_SHARES, sharesTransferData(address(0), account, 1, isCertificationExpired));
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, account, address(0)));
        authorizer.authorize(
            user, TRANSFER_RECEIPT, receiptTransferData(account, address(0), ids, amounts, isCertificationExpired)
        );
        vm.stopPrank();
    }

    /// Minting to a restricted `DEPOSIT` holder and burning from a restricted
    /// `WITHDRAW` holder pass, certified or not.
    function checkRestrictedMintBurnExempt(
        OffchainAssetReceiptVaultAuthorizerV1 authorizer,
        address initialAdmin,
        address sender,
        address user,
        address account,
        uint256[] memory ids,
        uint256[] memory amounts,
        bool isCertificationExpired
    ) internal {
        checkRestrictedMintBurnWithoutRole(
            authorizer, initialAdmin, sender, user, account, ids, amounts, isCertificationExpired
        );

        grant(authorizer, initialAdmin, DEPOSIT, account);

        vm.startPrank(sender);
        authorizer.authorize(user, TRANSFER_SHARES, sharesTransferData(address(0), account, 1, isCertificationExpired));
        authorizer.authorize(
            user, TRANSFER_RECEIPT, receiptTransferData(address(0), account, ids, amounts, isCertificationExpired)
        );
        vm.expectRevert(abi.encodeWithSelector(TransferRestricted.selector, account, address(0)));
        authorizer.authorize(user, TRANSFER_SHARES, sharesTransferData(account, address(0), 1, isCertificationExpired));
        vm.stopPrank();

        grant(authorizer, initialAdmin, WITHDRAW, account);

        vm.startPrank(sender);
        authorizer.authorize(user, TRANSFER_SHARES, sharesTransferData(account, address(0), 1, isCertificationExpired));
        authorizer.authorize(
            user, TRANSFER_RECEIPT, receiptTransferData(account, address(0), ids, amounts, isCertificationExpired)
        );
        vm.stopPrank();
    }
}
