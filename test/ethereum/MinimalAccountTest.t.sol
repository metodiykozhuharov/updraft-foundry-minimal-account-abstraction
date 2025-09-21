// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {MinimalAccount} from "src/ethereum/MinimalAccount.sol";
import {DeployMinimal} from "script/DeployMinimal.s.sol";
import {HelperConfig} from "script/HelperConfig.s.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {SendPackedUserOp, PackedUserOperation, IEntryPoint} from "script/SendPackedUserOp.s.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import {SIG_VALIDATION_FAILED, SIG_VALIDATION_SUCCESS} from "@account-abstraction/contracts/core/Helpers.sol";

// import {ZkSyncChainChecker} from "lib/foundry-devops/src/ZkSyncChainChecker.sol";

contract MinimalAccountTest is Test {
    using MessageHashUtils for bytes32;

    MinimalAccount minimalAccount;
    HelperConfig helperConfig;
    ERC20Mock usdc;
    SendPackedUserOp sendPackedUserOp;

    uint256 constant AMOUNT = 1e18;
    uint256 constant VALUE = 0;
    address randomUser = makeAddr("randomUser");

    function setUp() public {
        DeployMinimal deployMininal = new DeployMinimal();
        (helperConfig, minimalAccount) = deployMininal.deployMinimalAccount();
        usdc = new ERC20Mock();
        sendPackedUserOp = new SendPackedUserOp();
    }

    function helperGetOpsData()
        public
        returns (
            bytes memory functionData,
            bytes memory executeCallData,
            PackedUserOperation memory packedUserOp,
            bytes32 userOperationHash,
            PackedUserOperation[] memory ops
        )
    {
        // Use when directly call MinimalAccount.execute()
        functionData = abi.encodeWithSelector(
            ERC20Mock.mint.selector,
            address(minimalAccount),
            AMOUNT
        );

        // Use when Alt-Memepool node calls EntryPoint
        executeCallData = abi.encodeWithSelector(
            MinimalAccount.execute.selector,
            address(usdc),
            VALUE,
            functionData
        );

        // Pack an operation
        packedUserOp = sendPackedUserOp.generateSignedUserOperation(
            executeCallData,
            helperConfig.getConfig(),
            address(minimalAccount)
        );
        ops = new PackedUserOperation[](1);
        ops[0] = packedUserOp;

        // Get the hash of packed operation
        userOperationHash = IEntryPoint(helperConfig.getConfig().entryPoint)
            .getUserOpHash(packedUserOp);
    }

    function testOwnerCanExecuteCommands() public {
        // Arrange
        (bytes memory functionData, , , , ) = helperGetOpsData();

        // Act
        vm.startPrank(minimalAccount.owner());
        // We call as owner the MinimalAccount func execute() and say - "hey, call the function mint() from functionData of the contract from address(usdc) destination"
        minimalAccount.execute(address(usdc), VALUE, functionData);
        vm.stopPrank();

        // Assert
        assertEq(usdc.balanceOf(address(minimalAccount)), AMOUNT);
    }

    function testNonOwnerCannotExecuteCommands() public {
        // Arrange
        (bytes memory functionData, , , , ) = helperGetOpsData();

        // Act / Assert
        vm.prank(randomUser);
        vm.expectRevert(
            MinimalAccount.MinimalAccount__NotFromEntryPointOrOwner.selector
        );
        minimalAccount.execute(address(usdc), 0, functionData);
    }

    function testRecoverSignedOp() public {
        // Arrange
        (
            ,
            ,
            PackedUserOperation memory packedUserOp,
            bytes32 userOperationHash,

        ) = helperGetOpsData();

        // Act
        address actualSigner = ECDSA.recover(
            userOperationHash.toEthSignedMessageHash(),
            packedUserOp.signature
        );

        // Assert
        assertEq(actualSigner, minimalAccount.owner());
    }

    function testValidationOfUserOps() public {
        // Arrange
        (
            ,
            ,
            PackedUserOperation memory packedUserOp,
            bytes32 userOperationHash,

        ) = helperGetOpsData();

        uint256 missingAccountFunds = 1e18;
        vm.deal(address(minimalAccount), missingAccountFunds);

        // Act
        // EntryPoint -> MinimalAcount (validateUserOp())
        vm.prank(helperConfig.getConfig().entryPoint);
        uint256 validatinData = minimalAccount.validateUserOp(
            packedUserOp,
            userOperationHash,
            missingAccountFunds
        );

        assertEq(validatinData, SIG_VALIDATION_SUCCESS);
    }

    function testEntryPointCanExecuteCommands() public {
        // Arrange
        (, , , , PackedUserOperation[] memory ops) = helperGetOpsData();
        vm.deal(address(minimalAccount), AMOUNT);

        // Act
        // Alt-Memepool node -> EntryPoint -> MinimalAccount
        vm.prank(randomUser);
        IEntryPoint(helperConfig.getConfig().entryPoint).handleOps(
            ops,
            payable(randomUser)
        );

        // Assert
        assertEq(usdc.balanceOf(address(minimalAccount)), AMOUNT);
    }
}
