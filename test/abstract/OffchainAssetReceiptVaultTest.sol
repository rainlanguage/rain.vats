// SPDX-License-Identifier: LicenseRef-DCL-1.0
// SPDX-FileCopyrightText: Copyright (c) 2020 Rain Open Source Software Ltd
pragma solidity =0.8.25;

import {TestOffchainAssetReceiptVault} from "../concrete/TestOffchainAssetReceiptVault.sol";
import {Test, Vm} from "forge-std-1.17.0/src/Test.sol";
import {
    OffchainAssetReceiptVaultConfigV2,
    OffchainAssetReceiptVault,
    ReceiptVaultConfigV2
} from "src/abstract/OffchainAssetReceiptVault.sol";
import {
    OFFCHAIN_ASSET_RECEIPT_VAULT_CONFIG_V4_TAG,
    OffchainAssetReceiptVaultConfigV4
} from "../../src/interface/IOffchainAssetReceiptVaultV2.sol";
import {
    OffchainAssetReceiptVaultRbacV1,
    OFFCHAIN_ASSET_RECEIPT_VAULT_RBAC_V1_VALUE_TYPE
} from "../../src/lib/LibOffchainAssetReceiptVaultRbac.sol";
import {Receipt as ReceiptContract} from "../../src/concrete/receipt/Receipt.sol";
import {TestOffchainAssetReceipt} from "../concrete/TestOffchainAssetReceipt.sol";
import {
    OffchainAssetReceiptVaultAuthorizerV1,
    OffchainAssetReceiptVaultAuthorizerV1ConfigV2,
    OFFCHAIN_ASSET_RECEIPT_VAULT_AUTHORIZER_V1_CONFIG_V2_TAG,
    RESTRICT_TRANSFER
} from "../../src/concrete/authorize/OffchainAssetReceiptVaultAuthorizerV1.sol";
import {IAuthorizeV1} from "../../src/interface/IAuthorizeV1.sol";
import {UpgradeableBeacon} from "@openzeppelin-contracts-5.7.0/proxy/beacon/UpgradeableBeacon.sol";
import {Clones} from "@openzeppelin-contracts-5.7.0/proxy/Clones.sol";
import {ICloneableFactoryV7} from "rain-factory-0.2.40/src/interface/ICloneableFactoryV7.sol";
import {
    DEPLOYED_ADDRESS as CLONE_FACTORY_ADDRESS,
    RUNTIME_CODE as CLONE_FACTORY_RUNTIME_CODE
} from "rain-factory-deploy-0.2.29/src/generated/0_2_21/CloneFactory.sol";
import {IConfigRegistryV5} from "rain-deploy-0.1.62/src/interface/IConfigRegistryV5.sol";
import {
    DEPLOYED_ADDRESS as CONFIG_REGISTRY_ADDRESS,
    RUNTIME_CODE as CONFIG_REGISTRY_RUNTIME_CODE
} from "rain-deploy-0.1.62/src/generated/0_1_57/ConfigRegistry.sol";

/// Vaults as production makes them: a registry beacon proxy over the vault
/// beacon, initialized from an RBAC binding in the pinned `ConfigRegistry`
/// that names one fresh authorizer, with a registry beacon proxy receipt.
contract OffchainAssetReceiptVaultTest is Test {
    address internal constant VAULT_AUTHORITY = address(uint160(uint256(keccak256("vault-authority"))));
    bytes32 internal constant VAULT_BEACON_NAME = keccak256("vault-beacon");
    bytes32 internal constant RECEIPT_BEACON_NAME = keccak256("receipt-beacon");

    OffchainAssetReceiptVault internal immutable iImplementation;
    OffchainAssetReceiptVaultAuthorizerV1 internal immutable iAuthorizerImplementation;
    ReceiptContract internal immutable iReceiptImplementation;
    UpgradeableBeacon internal immutable iVaultBeacon;
    UpgradeableBeacon internal immutable iReceiptBeacon;

    /// Keys each vault's RBAC binding under its own name.
    uint256 internal sVaultCount;
    /// Keys each authorizer's initial admin binding under its own name.
    uint256 internal sAuthorizerCount;

    constructor() {
        iReceiptImplementation = ReceiptContract(address(new TestOffchainAssetReceipt()));
        iImplementation = new TestOffchainAssetReceiptVault();
        iAuthorizerImplementation = new OffchainAssetReceiptVaultAuthorizerV1();
        iVaultBeacon = new UpgradeableBeacon(address(iImplementation), address(this));
        iReceiptBeacon = new UpgradeableBeacon(address(iReceiptImplementation), address(this));
        // In place before any test reads an address's code, so a fuzzed
        // address that excludes contracts excludes these.
        vm.etch(CONFIG_REGISTRY_ADDRESS, CONFIG_REGISTRY_RUNTIME_CODE);
        vm.etch(CLONE_FACTORY_ADDRESS, CLONE_FACTORY_RUNTIME_CODE);
        vm.startPrank(VAULT_AUTHORITY);
        IConfigRegistryV5(CONFIG_REGISTRY_ADDRESS)
            .registerV5(VAULT_AUTHORITY, VAULT_BEACON_NAME, "address", abi.encode(address(iVaultBeacon)), "");
        IConfigRegistryV5(CONFIG_REGISTRY_ADDRESS)
            .registerV5(VAULT_AUTHORITY, RECEIPT_BEACON_NAME, "address", abi.encode(address(iReceiptBeacon)), "");
        vm.stopPrank();
    }

    /// Authorizer `initialize` data naming `initialAdminName` under `authority`.
    function encodeAuthorizerConfig(address authority, bytes32 initialAdminName) internal pure returns (bytes memory) {
        return abi.encode(
            OFFCHAIN_ASSET_RECEIPT_VAULT_AUTHORIZER_V1_CONFIG_V2_TAG,
            OffchainAssetReceiptVaultAuthorizerV1ConfigV2({authority: authority, initialAdminName: initialAdminName})
        );
    }

    /// Authorizer `initialize` data whose initial admin is `admin`, bound under
    /// a fresh name.
    function authorizerInitData(address admin) internal returns (bytes memory) {
        bytes32 initialAdminName = keccak256(abi.encode("authorizer-initial-admin", sAuthorizerCount++));
        vm.prank(VAULT_AUTHORITY);
        IConfigRegistryV5(CONFIG_REGISTRY_ADDRESS)
            .registerV5(VAULT_AUTHORITY, initialAdminName, "address", abi.encode(admin), "");
        return encodeAuthorizerConfig(VAULT_AUTHORITY, initialAdminName);
    }

    /// A vault owned by `admin`, with a fresh authorizer administered by it.
    function createVault(address admin, string memory shareName, string memory shareSymbol)
        internal
        returns (OffchainAssetReceiptVault)
    {
        OffchainAssetReceiptVaultAuthorizerV1 authorizer =
            OffchainAssetReceiptVaultAuthorizerV1(Clones.clone(address(iAuthorizerImplementation)));
        authorizer.initialize(authorizerInitData(admin));
        bytes32 rbacName = keccak256(abi.encode("vault-rbac", sVaultCount++));

        vm.prank(VAULT_AUTHORITY);
        IConfigRegistryV5(CONFIG_REGISTRY_ADDRESS)
            .registerV5(
                VAULT_AUTHORITY,
                rbacName,
                OFFCHAIN_ASSET_RECEIPT_VAULT_RBAC_V1_VALUE_TYPE,
                abi.encode(OffchainAssetReceiptVaultRbacV1({owner: admin, authorizer: authorizer})),
                ""
            );
        OffchainAssetReceiptVault vault = OffchainAssetReceiptVault(
            payable(ICloneableFactoryV7(CLONE_FACTORY_ADDRESS)
                    .registryBeaconProxy(
                        CONFIG_REGISTRY_ADDRESS,
                        VAULT_AUTHORITY,
                        VAULT_BEACON_NAME,
                        abi.encode(
                            OFFCHAIN_ASSET_RECEIPT_VAULT_CONFIG_V4_TAG,
                            OffchainAssetReceiptVaultConfigV4({
                            name: shareName,
                            symbol: shareSymbol,
                            authority: VAULT_AUTHORITY,
                            rbacName: rbacName,
                            receiptBeaconName: RECEIPT_BEACON_NAME,
                            metadata: "",
                            domainConfig: abi.encode("domain")
                        })
                        ),
                        bytes32(0)
                    ))
        );
        return vault;
    }

    /// `admin` takes `RESTRICT_TRANSFER` and sets `account` restricted. Ends any
    /// active prank.
    function restrictTransfer(OffchainAssetReceiptVault vault, address admin, address account) internal {
        OffchainAssetReceiptVaultAuthorizerV1 authorizer =
            OffchainAssetReceiptVaultAuthorizerV1(address(vault.authorizer()));
        vm.startPrank(admin);
        authorizer.grantRole(RESTRICT_TRANSFER, admin);
        authorizer.setTransferRestricted(account, true);
        vm.stopPrank();
    }

    function getReceipt(Vm.Log[] memory logs) internal pure returns (ReceiptContract) {
        // Find the OffchainAssetReceiptVaultInitialized event log
        address receiptAddress = address(0);
        bool eventFound = false; // Flag to indicate whether the event log was found
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics[0] == OffchainAssetReceiptVault.OffchainAssetReceiptVaultInitializedV2.selector) {
                // Decode the event data
                (, OffchainAssetReceiptVaultConfigV2 memory config) =
                    abi.decode(logs[i].data, (address, OffchainAssetReceiptVaultConfigV2));
                receiptAddress = config.receiptVaultConfig.receipt;
                eventFound = true; // Set the flag to true since event log was found
                break;
            }
        }
        // Return an receipt contract
        return ReceiptContract(receiptAddress);
    }
}
