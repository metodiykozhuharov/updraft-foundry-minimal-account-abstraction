// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {EntryPoint} from "lib/account-abstraction/contracts/core/EntryPoint.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";

contract HelperConfig is Script {
    error HelperConfig__InvalidChainId();

    struct NetworkConfig {
        address entryPoint; // The Entry point contract
        address usdc; // THe ERC20 token address.
        address account; // The owner of the MinimalAccount and the address to receive the fees
        address spender; // The account that will be approved to spend ERC20 in our interaction script
    }

    uint256 constant ETH_SEPOLIA_CHAIN_ID = 11155111;
    // Sepoilia EntryPoint / EntryPoint v0.8
    address constant ETH_SEPOLIA_ENTRY_POINT =
        0x4337084D9E255Ff0702461CF8895CE9E3b5Ff108;

    uint256 constant ZKSYN_SEPOLIA_CHAIN_ID = 300;
    uint256 constant LOCAL_CHAIN_ID = 31337;

    /////////////////////////////
    // !!! UPDATE SECTION !!! //
    ////////////////////////////
    // To be upddated: BURNER_WALLET, SPENDER_WALLET, ETH_SEPOLIA_ERC20
    // Your burner wallet - the one which deployes the MinimalAccount and will own it.
    address constant BURNER_WALLET = 0x82e6dbf306F399Cc89eC33C52EeBBB80F842472F;
    // The account that will be approved to spend ERC20
    address constant SPENDER_WALLET =
        0x21e8f8781acca4736cB098b4e31379A4aCc423b1;
    // Some ERC20 address
    address constant ETH_SEPOLIA_ERC20 =
        0x5A1C873BFFB9A0236175E5586fF2CDcCAcaE2f55;

    address constant ANVIL_DEFAULT_ACCOUNT =
        0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;

    NetworkConfig public localNetworkConfig;
    mapping(uint256 chainId => NetworkConfig) public networkConfigs;

    constructor() {
        networkConfigs[ETH_SEPOLIA_CHAIN_ID] = getEthSepoliaConfig();
        networkConfigs[ZKSYN_SEPOLIA_CHAIN_ID] = getZkSyncSepoliaConfig();
    }

    function getConfig() public returns (NetworkConfig memory) {
        return getConfigByChainId(block.chainid);
    }

    function getConfigByChainId(
        uint256 chainId
    ) public returns (NetworkConfig memory) {
        if (chainId == LOCAL_CHAIN_ID) {
            return getOrCreateAnvilEthConfig();
        } else if (networkConfigs[chainId].account != address(0)) {
            return networkConfigs[chainId];
        } else {
            revert HelperConfig__InvalidChainId();
        }
    }

    function getEthSepoliaConfig() public pure returns (NetworkConfig memory) {
        return
            NetworkConfig({
                entryPoint: ETH_SEPOLIA_ENTRY_POINT,
                usdc: ETH_SEPOLIA_ERC20,
                account: BURNER_WALLET,
                spender: SPENDER_WALLET
            });
    }

    function getZkSyncSepoliaConfig()
        public
        pure
        returns (NetworkConfig memory)
    {
        return
            NetworkConfig({
                entryPoint: address(0), // There is no entrypoint in zkSync!
                usdc: 0x5A7d6b2F92C77FAD6CCaBd7EE0624E64907Eaf3E, // not the real USDC on zksync sepolia
                account: BURNER_WALLET,
                spender: SPENDER_WALLET
            });
    }

    function getOrCreateAnvilEthConfig() public returns (NetworkConfig memory) {
        if (localNetworkConfig.account != address(0)) {
            return localNetworkConfig;
        }

        // deploy mocks
        console.log("Deploying mocks...");
        vm.startBroadcast(ANVIL_DEFAULT_ACCOUNT);
        EntryPoint entryPoint = new EntryPoint();
        ERC20Mock erc20Mock = new ERC20Mock();
        vm.stopBroadcast();
        console.log("Mocks deployed!");

        localNetworkConfig = NetworkConfig({
            entryPoint: address(entryPoint),
            usdc: address(erc20Mock),
            account: ANVIL_DEFAULT_ACCOUNT,
            spender: ANVIL_DEFAULT_ACCOUNT // we test with transfer token and made up account, so adding this just to complete the config.
        });
        return localNetworkConfig;
    }
}
