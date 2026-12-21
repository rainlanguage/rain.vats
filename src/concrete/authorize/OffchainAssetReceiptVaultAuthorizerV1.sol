// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {IAuthorizeV1, Unauthorized} from "../../interface/IAuthorizeV1.sol";

import {AccessControlUpgradeable} from "@openzeppelin-contracts-upgradeable-5.7.0/access/AccessControlUpgradeable.sol";
import {IAccessControl} from "@openzeppelin-contracts-5.7.0/access/IAccessControl.sol";
import {ICloneableV2, ICLONEABLE_V2_SUCCESS} from "rain-factory-0.2.40/src/interface/ICloneableV2.sol";
import {
    CONFISCATE_RECEIPT,
    CONFISCATE_SHARES,
    CERTIFY,
    DEPOSIT,
    WITHDRAW,
    TRANSFER_SHARES,
    TRANSFER_RECEIPT,
    TransferSharesStateChange,
    TransferReceiptStateChange,
    ConfiscateSharesStateChange,
    ConfiscateReceiptStateChange
} from "../../abstract/OffchainAssetReceiptVault.sol";
import {IERC165} from "@openzeppelin-contracts-5.7.0/utils/introspection/IERC165.sol";
import {LibConfigRegistry} from "rain-deploy-0.1.62/src/lib/LibConfigRegistry.sol";
import {
    INITIAL_ADMIN_VALUE_TYPE_HASH,
    LibOffchainAssetReceiptVaultInitialAdmin
} from "../../lib/LibOffchainAssetReceiptVaultInitialAdmin.sol";

/// Thrown when the admin is address zero.
error ZeroInitialAdmin();

/// Thrown when `initialize` data does not lead with
/// `OFFCHAIN_ASSET_RECEIPT_VAULT_AUTHORIZER_V1_CONFIG_V2_TAG`.
/// @param version The leading word, or zero for data shorter than a word.
error UnknownAuthorizerConfigVersion(bytes32 version);

/// Thrown when `initialize` data is not the canonical ABI encoding of the
/// version tag and `OffchainAssetReceiptVaultAuthorizerV1ConfigV2`.
error NonCanonicalAuthorizerConfig();

/// Thrown when a transfer is attempted by an unpriviledged account during system
/// freeze due to certification lapse.
/// @param from The account the transfer is from.
/// @param to The account the transfer is to.
error CertificationExpired(address from, address to);

/// Thrown when a transfer is from or to a transfer restricted account and no
/// exemption applies.
/// @param from The account the transfer is from.
/// @param to The account the transfer is to.
error TransferRestricted(address from, address to);

/// Thrown when a confiscation targets an account that is not transfer
/// restricted.
/// @param confiscatee The account the confiscation targets.
error ConfiscateeNotRestricted(address confiscatee);

/// @dev Rolename for setting and clearing per-account transfer restrictions.
bytes32 constant RESTRICT_TRANSFER = keccak256("RESTRICT_TRANSFER");
/// @dev Rolename for transfer restriction admins.
bytes32 constant RESTRICT_TRANSFER_ADMIN = keccak256("RESTRICT_TRANSFER_ADMIN");

/// @dev String ID for the OffchainAssetReceiptVaultAuthorizerV1 storage
/// location v1.
string constant OFFCHAIN_ASSET_RECEIPT_VAULT_AUTHORIZER_V1_STORAGE_ID =
    "rain.storage.offchain-asset-receipt-vault-authorizer.1";

/// @dev "rain.storage.offchain-asset-receipt-vault-authorizer.1"
bytes32 constant OFFCHAIN_ASSET_RECEIPT_VAULT_AUTHORIZER_V1_STORAGE_LOCATION =
    0x5da940a24f79c42256892d7188ebc3144728e6348fc497774cd884740b3bc100;

/// @dev Rolename for certify admins.
bytes32 constant CERTIFY_ADMIN = keccak256("CERTIFY_ADMIN");
/// @dev Rolename for confiscating shares admins.
bytes32 constant CONFISCATE_SHARES_ADMIN = keccak256("CONFISCATE_SHARES_ADMIN");
/// @dev Rolename for confiscating receipts admins.
bytes32 constant CONFISCATE_RECEIPT_ADMIN = keccak256("CONFISCATE_RECEIPT_ADMIN");
/// @dev Rolename for deposit admins.
bytes32 constant DEPOSIT_ADMIN = keccak256("DEPOSIT_ADMIN");
/// @dev Rolename for withdraw admins.
bytes32 constant WITHDRAW_ADMIN = keccak256("WITHDRAW_ADMIN");

/// @dev The version tag leading `OffchainAssetReceiptVaultAuthorizerV1`
/// `initialize` data: `abi.encode(TAG, config)`. An implementation rejects a
/// tag it does not know, so data written for a later implementation reverts on
/// an earlier one instead of being misread.
bytes32 constant OFFCHAIN_ASSET_RECEIPT_VAULT_AUTHORIZER_V1_CONFIG_V2_TAG =
    keccak256("OffchainAssetReceiptVaultAuthorizerV1ConfigV2");

/// @dev The resolved config `_initialize` takes.
/// @param initialAdmin The initial admin of the contract.
struct OffchainAssetReceiptVaultAuthorizerV1Config {
    address initialAdmin;
}

/// The config `OffchainAssetReceiptVaultAuthorizerV1.initialize` takes after
/// its version tag. It names the admin binding, not the admin, so the same
/// data initializes a clone at one address on every chain while each chain
/// binds its own admin.
/// @param authority The `ConfigRegistry` authority whose binding of
/// `initialAdminName` is trusted for the initial admin.
/// @param initialAdminName The name the initial admin is resolved from, once,
/// at `initialize`. A later rebind moves no roles.
struct OffchainAssetReceiptVaultAuthorizerV1ConfigV2 {
    address authority;
    bytes32 initialAdminName;
}

/// @title OffchainAssetReceiptVaultAuthorizorV1
/// Implements the IAuthorizeV1 interface and provides a simple role based
/// access control for the OffchainAssetReceiptVault.
///
/// Confiscation is two step. `RESTRICT_TRANSFER` restricts an account, which
/// stops it sending or receiving shares and receipts, then `CONFISCATE_SHARES`
/// or `CONFISCATE_RECEIPT` can take from it. Confiscation of an unrestricted
/// account reverts, so a confiscator key alone cannot take tokens.
contract OffchainAssetReceiptVaultAuthorizerV1 is IAuthorizeV1, ICloneableV2, AccessControlUpgradeable {
    /// Emitted when an account's transfer restriction is set or cleared.
    /// @param sender The `RESTRICT_TRANSFER` holder making the change.
    /// @param account The account whose restriction changed.
    /// @param restricted Whether the account is now restricted.
    event TransferRestrictionSet(address sender, address account, bool restricted);

    /// @param transferRestricted Accounts that cannot send or receive shares or
    /// receipts, and that confiscation can take from.
    /// @custom:storage-location erc7201:rain.storage.offchain-asset-receipt-vault-authorizer.1
    struct OffchainAssetReceiptVaultAuthorizerV17201Storage {
        mapping(address account => bool) transferRestricted;
    }

    /// @dev Accessor for the offchain asset receipt vault authorizer v1
    /// storage.
    function getStorageOffchainAssetReceiptVaultAuthorizerV1()
        private
        pure
        returns (OffchainAssetReceiptVaultAuthorizerV17201Storage storage s)
    {
        assembly ("memory-safe") {
            s.slot := OFFCHAIN_ASSET_RECEIPT_VAULT_AUTHORIZER_V1_STORAGE_LOCATION
        }
    }

    constructor() {
        _disableInitializers();
    }

    /// Resolves the initial admin from the registry and initializes with it.
    /// @param data `abi.encode(OFFCHAIN_ASSET_RECEIPT_VAULT_AUTHORIZER_V1_CONFIG_V2_TAG, config)`.
    /// @inheritdoc ICloneableV2
    function initialize(bytes memory data) external virtual override initializer returns (bytes32) {
        if (data.length < 0x20) {
            revert UnknownAuthorizerConfigVersion(bytes32(0));
        }
        bytes32 version = abi.decode(data, (bytes32));
        if (version != OFFCHAIN_ASSET_RECEIPT_VAULT_AUTHORIZER_V1_CONFIG_V2_TAG) {
            revert UnknownAuthorizerConfigVersion(version);
        }
        // The factory hashes the raw `data` into the address, so without these
        // checks one config has many addresses.
        if (data.length != 0x60) {
            revert NonCanonicalAuthorizerConfig();
        }
        (, uint256 authorityWord) = abi.decode(data, (bytes32, uint256));
        if (authorityWord >> 160 != 0) {
            revert NonCanonicalAuthorizerConfig();
        }
        (, address authority, bytes32 initialAdminName) = abi.decode(data, (bytes32, address, bytes32));

        // When the binding was written does not matter here.
        //slither-disable-next-line unused-return
        (bytes memory adminValue,) =
            LibConfigRegistry.resolve(authority, initialAdminName, INITIAL_ADMIN_VALUE_TYPE_HASH);
        address initialAdmin =
            LibOffchainAssetReceiptVaultInitialAdmin.decodeCanonical(authority, initialAdminName, adminValue);

        return _initialize(OffchainAssetReceiptVaultAuthorizerV1Config({initialAdmin: initialAdmin}));
    }

    /// Initialization logic without the initializer modifier so inheriting
    /// contracts can access it and be the initializer. Accepts the decoded
    /// config so child contracts don't need to double-decode.
    function _initialize(OffchainAssetReceiptVaultAuthorizerV1Config memory config) internal virtual returns (bytes32) {
        __AccessControl_init();

        // The config admin MUST be set.
        if (config.initialAdmin == address(0)) {
            revert ZeroInitialAdmin();
        }

        // Define all admin roles. Note that admins can admin each other which
        // is a double edged sword. ANY admin can forcibly take over the entire
        // role by removing all other admins.
        _setRoleAdmin(CERTIFY, CERTIFY_ADMIN);
        _setRoleAdmin(CERTIFY_ADMIN, CERTIFY_ADMIN);

        _setRoleAdmin(CONFISCATE_RECEIPT, CONFISCATE_RECEIPT_ADMIN);
        _setRoleAdmin(CONFISCATE_RECEIPT_ADMIN, CONFISCATE_RECEIPT_ADMIN);

        _setRoleAdmin(CONFISCATE_SHARES, CONFISCATE_SHARES_ADMIN);
        _setRoleAdmin(CONFISCATE_SHARES_ADMIN, CONFISCATE_SHARES_ADMIN);

        _setRoleAdmin(DEPOSIT, DEPOSIT_ADMIN);
        _setRoleAdmin(DEPOSIT_ADMIN, DEPOSIT_ADMIN);

        _setRoleAdmin(WITHDRAW, WITHDRAW_ADMIN);
        _setRoleAdmin(WITHDRAW_ADMIN, WITHDRAW_ADMIN);

        _setRoleAdmin(RESTRICT_TRANSFER, RESTRICT_TRANSFER_ADMIN);
        _setRoleAdmin(RESTRICT_TRANSFER_ADMIN, RESTRICT_TRANSFER_ADMIN);

        _grantRole(CERTIFY_ADMIN, config.initialAdmin);
        _grantRole(CONFISCATE_RECEIPT_ADMIN, config.initialAdmin);
        _grantRole(CONFISCATE_SHARES_ADMIN, config.initialAdmin);
        _grantRole(DEPOSIT_ADMIN, config.initialAdmin);
        _grantRole(WITHDRAW_ADMIN, config.initialAdmin);
        _grantRole(RESTRICT_TRANSFER_ADMIN, config.initialAdmin);

        return ICLONEABLE_V2_SUCCESS;
    }

    /// Sets or clears the transfer restriction on `account`.
    /// @param account The account to restrict or unrestrict.
    /// @param restricted Whether `account` is restricted.
    function setTransferRestricted(address account, bool restricted) external onlyRole(RESTRICT_TRANSFER) {
        getStorageOffchainAssetReceiptVaultAuthorizerV1().transferRestricted[account] = restricted;
        emit TransferRestrictionSet(_msgSender(), account, restricted);
    }

    /// @param account The account to check.
    /// @return Whether `account` is transfer restricted.
    function isTransferRestricted(address account) public view returns (bool) {
        return getStorageOffchainAssetReceiptVaultAuthorizerV1().transferRestricted[account];
    }

    /// @inheritdoc IERC165
    function supportsInterface(bytes4 interfaceId) public view virtual override returns (bool) {
        return interfaceId == type(IAuthorizeV1).interfaceId || interfaceId == type(ICloneableV2).interfaceId
            || interfaceId == type(IAccessControl).interfaceId || super.supportsInterface(interfaceId);
    }

    /// Permissions are treated as roles in this implementation. This makes the
    /// implementation roughly equivalent overall to the `onlyRole` modifier in
    /// OpenZeppelin's AccessControl.
    ///
    /// Transfers of shares and receipts are not RBAC. Everyone can transfer
    /// unless one of these applies, in order:
    /// - Minting to a `DEPOSIT` holder and burning from a `WITHDRAW` holder are
    ///   always allowed, so the system can be repaired.
    /// - A confiscation transfer, from a restricted account to the confiscator
    ///   who is the user, is allowed.
    /// - A transfer from or to a restricted account reverts.
    /// - While certification is expired, only a confiscator as the user can
    ///   transfer.
    ///
    /// `CONFISCATE_SHARES` and `CONFISCATE_RECEIPT` additionally require the
    /// confiscatee to be restricted.
    /// @inheritdoc IAuthorizeV1
    function authorize(address user, bytes32 permission, bytes memory data) public virtual override {
        if (permission == TRANSFER_SHARES || permission == TRANSFER_RECEIPT) {
            address from;
            address to;
            bool isCertificationExpired;
            bool isConfiscator;
            if (permission == TRANSFER_SHARES) {
                TransferSharesStateChange memory transferSharesStateChange =
                    abi.decode(data, (TransferSharesStateChange));
                from = transferSharesStateChange.from;
                to = transferSharesStateChange.to;
                isCertificationExpired = transferSharesStateChange.isCertificationExpired;
                isConfiscator = hasRole(CONFISCATE_SHARES, user);
            } else {
                TransferReceiptStateChange memory transferReceiptStateChange =
                    abi.decode(data, (TransferReceiptStateChange));
                from = transferReceiptStateChange.from;
                to = transferReceiptStateChange.to;
                isCertificationExpired = transferReceiptStateChange.isCertificationExpired;
                isConfiscator = hasRole(CONFISCATE_RECEIPT, user);
            }

            if ((from == address(0) && hasRole(DEPOSIT, to)) || (to == address(0) && hasRole(WITHDRAW, from))) {
                return;
            }

            bool isFromRestricted = isTransferRestricted(from);
            if (isConfiscator && isFromRestricted && to == user) {
                return;
            }

            if (isFromRestricted || isTransferRestricted(to)) {
                revert TransferRestricted(from, to);
            }

            if (isCertificationExpired && !isConfiscator) {
                revert CertificationExpired(from, to);
            }

            return;
        } else if (permission == CONFISCATE_SHARES || permission == CONFISCATE_RECEIPT) {
            address confiscatee = permission == CONFISCATE_SHARES
                ? abi.decode(data, (ConfiscateSharesStateChange)).confiscatee
                : abi.decode(data, (ConfiscateReceiptStateChange)).confiscatee;
            if (!isTransferRestricted(confiscatee)) {
                revert ConfiscateeNotRestricted(confiscatee);
            }
            if (hasRole(permission, user)) {
                return;
            }
        } else if (hasRole(permission, user)) {
            return;
        }

        revert Unauthorized(user, permission, data);
    }
}
