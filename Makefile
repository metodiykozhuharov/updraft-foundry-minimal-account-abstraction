-include .env

.PHONY: all test deploy local

install :
		forge install foundry-rs/forge-std && forge install Cyfrin/foundry-devops && forge install OpenZeppelin/openzeppelin-contracts && forge install eth-infinitism/account-abstraction@v0.7.0 && forge install cyfrin/foundry-era-contracts

#### LOCAL ####

local-test : 
		forge test

# Make sure anvil is running before execute deploy
local-deploy : 
		forge script script/DeployMinimal.s.sol:DeployMinimal --rpc-url $(LOC_RPC_URL) --private-key $(LOC_PRIVATE_KEY) --broadcast -vvvv

local-sendPackedUserOp :
		@forge script script/SendPackedUserOp.s.sol:SendPackedUserOp --rpc-url $(LOC_RPC_URL) --private-key $(LOC_PRIVATE_KEY) --broadcast -vvvv

#### SEPOLIA ####

sepolia-test : 
		forge test --fork-url $(ETH_SEPOLIA_RPC_URL)

# In order to import a wallet with Private Key -> cast wallet import my-sepolia-account --interactive
# --slow -> gives enough time for contract verification. 
sepolia-deploy :
		@forge script script/DeployMinimal.s.sol:DeployMinimal --rpc-url $(ETH_SEPOLIA_RPC_URL) --account my-sepolia-account --broadcast --verify --etherscan-api-key $(ETHERSCAN_API_KEY) --slow -vvvv

sepolia-sendPackedUserOp :
		@forge script script/SendPackedUserOp.s.sol:SendPackedUserOp --rpc-url $(ETH_SEPOLIA_RPC_URL) --account my-sepolia-account --broadcast --slow -vvvv
