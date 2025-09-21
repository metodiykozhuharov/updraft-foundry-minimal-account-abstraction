// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IAccount} from "@account-abstraction/contracts/interfaces/IAccount.sol";
import {PackedUserOperation} from "@account-abstraction/contracts/interfaces/PackedUserOperation.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {SIG_VALIDATION_FAILED, SIG_VALIDATION_SUCCESS} from "@account-abstraction/contracts/core/Helpers.sol";
import {IEntryPoint} from "@account-abstraction/contracts/interfaces/IEntryPoint.sol";

/**
 * @title MinimalAccount
 * @author Metodiy Kozhuharov
 * @notice Minimalistic contract to demonstrate how Account Abstraction works.
 *
 * The flow is: Alt-Memepool Node -> EntryPoint contract -> MinimalAccount -> <whatever is in the user operations>
 *
 * @notice Alt-mempool node -> Off-chain network layer that holds UserOperations before they are picked up by a bundler. Works like a parallel mempool, separate from Ethereum's native transaction mempool
 *
 * @notice Bundler -> Off-chain actor that collects UserOperations from the alt-mempool, bundles them, and submits them to the EntryPoint contract on-chain.
 *
 * @notice EntryPoint -> On-chain contract defined by EIP-4337. Validates UserOperations, handles gas payments, and forwards execution to the user's smart account.
 *
 * @notice MinimalAccount -> Example implementation of a smart contract wallet (smart account). This is the "executing smart contract" that actually performs the user’s desired actions once called by the EntryPoint.
 */
contract MinimalAccount is IAccount, Ownable {
    ////////////////////////////
    // Error Codes
    ////////////////////////////
    error MinimalAccount__NotFromEntryPoint();
    error MinimalAccount__NotFromEntryPointOrOwner();
    error MinimalAccount__CallFailed(bytes);

    ////////////////////////////
    // State variables
    ////////////////////////////
    IEntryPoint private immutable i_entryPoint;

    ////////////////////////////
    // Modifiers
    ////////////////////////////
    /**
     * For functions wich will be called only by EntryPoint contract
     */
    modifier requireFromEntryPoint() {
        if (msg.sender != address(i_entryPoint)) {
            revert MinimalAccount__NotFromEntryPoint();
        }
        _;
    }

    /**
     * For functions which will be called by EntryPoint contract and by the owner, for example if we want to call it also from Metamask.
     */
    modifier requireFromEntryPointOrOwner() {
        if (msg.sender != address(i_entryPoint) && msg.sender != owner()) {
            revert MinimalAccount__NotFromEntryPointOrOwner();
        }
        _;
    }

    ////////////////////////////
    // Functions
    ////////////////////////////
    constructor(address _entryPoint) Ownable(msg.sender) {
        i_entryPoint = IEntryPoint(_entryPoint);
    }

    ////////////////////////////
    // Receive & Fallbak
    ////////////////////////////
    receive() external payable {}

    ////////////////////////////
    // Public & External
    ////////////////////////////
    /**
     * This is the function which the EntryPoint contract will call to execute user operations
     * @param _destination -> This would be the address against which we will execute function
     * @param _value -> the value if we allso send funds
     * @param _functionData -> the function data which will include function selector and params
     */
    function execute(
        address _destination,
        uint256 _value,
        bytes calldata _functionData
    ) external requireFromEntryPointOrOwner {
        (bool success, bytes memory results) = _destination.call{value: _value}(
            _functionData
        );

        if (!success) {
            revert MinimalAccount__CallFailed(results);
        }
    }

    /**
     * EntryPoint will call this function before call function execute()
     */
    function validateUserOp(
        PackedUserOperation calldata userOp,
        bytes32 userOpHash,
        uint256 missingAccountFunds
    ) external requireFromEntryPoint returns (uint256 validationData) {
        validationData = _validateSignature(userOp, userOpHash);
        // _validateNonce() -> a good practice to have it implemented
        // For example if the EntryPoint needs some funds in order to execute commands
        _payPrefund(missingAccountFunds);
    }

    ////////////////////////////
    // Internal & Private
    ////////////////////////////
    // EIP-191 version of the signed hash
    function _validateSignature(
        PackedUserOperation calldata _userOp,
        bytes32 _userOpHash
    ) internal view returns (uint256 validationData) {
        bytes32 ethSignedMessageHash = MessageHashUtils.toEthSignedMessageHash(
            _userOpHash
        );

        address signer = ECDSA.recover(ethSignedMessageHash, _userOp.signature);

        if (signer != owner()) {
            return SIG_VALIDATION_FAILED;
        }

        return SIG_VALIDATION_SUCCESS;
    }

    function _payPrefund(uint256 _missingAccountFunds) internal {
        if (_missingAccountFunds != 0) {
            (bool success, ) = payable(msg.sender).call{
                value: _missingAccountFunds,
                gas: type(uint256).max
            }("");
            (success);
        }
    }

    ////////////////////////////
    // View & Pure
    ////////////////////////////
    function getEntryPoint() public view returns (address) {
        return address(i_entryPoint);
    }
}
