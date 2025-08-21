// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;


import {Test} from "forge-std/Test.sol";
import {CWSol} from "../src/CWSol.sol";

contract CWSolTest is Test {
    CWSol public cwsol;

    address public owner;
    address public bridgeOperator;
    address public user1;
    address public user2;

    // Test constants
    uint256 constant MINT_AMOUNT = 100 * 10**9; // 100 SOL
    uint256 constant LARGE_MINT = 2000 * 10**9; // 2000 SOL (exceeds max)
    bytes32 constant SOLANA_TX_HASH = keccak256("test_tx_hash");
    string constant SOLANA_ADDRESS = "9WzDXwBbmkg8ZTbNMqUxvQRAyrZzDsGYdLVL9zYtAWWM";

    function setUp() public {
        owner = makeAddr("owner");
        bridgeOperator = makeAddr("bridgeOperator");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");

        vm.prank(owner);
        cwsol = new CWSol(owner, bridgeOperator);
    }
   
    //test deployment
    function test_DeploymentSuccess() public view {
        assertEq(cwsol.name(), "Crossbridge Wrapped SOL");
        assertEq(cwsol.symbol(), "CWSol");
        assertEq(cwsol.decimals(), 9);
        assertEq(cwsol.owner(), owner);
        assertEq(cwsol.bridgeOperator(), bridgeOperator);
    }

    function test_RevertDeploymentWithZeroAddress() public {
        vm.expectRevert("invalide bridge operator");
        vm.prank(owner);
        new CWSol(owner, address(0));
    }
    

    //minting test 
    
    function test_MintSuccess() public {
        vm.prank(bridgeOperator);
        cwsol.mint(user1,MINT_AMOUNT, SOLANA_TX_HASH);
        
        assertEq(cwsol.balanceOf(user1), MINT_AMOUNT);
        assertTrue(cwsol.processedTxs(SOLANA_TX_HASH));
    }

    function test_MintEmitsEvent() public {
        vm.expectEmit(true, true, false, true);
        emit CWSol.Minted(user1, MINT_AMOUNT, SOLANA_TX_HASH);
        
        vm.prank(bridgeOperator);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);
    }
    
    function test_RevertMintNotBridgeOperator() public {
        vm.expectRevert("Only bridge Operator ");
        vm.prank(user1);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);
    }


    function test_RevertMintZeroAmount() public{
        vm.expectRevert("amount must be greather than zero");
        vm.prank(bridgeOperator);
        cwsol.mint(user1, 0, SOLANA_TX_HASH);
    }

    function test_RevertMintExceedsMaxAmount() public {
        vm.expectRevert("amount maximuim per mint ");
        vm.prank(bridgeOperator);
        cwsol.mint(user1,LARGE_MINT, SOLANA_TX_HASH);
    }

    function test_RevertMintDuplicateTransaction() public {
        
        //this is the first one , i mean first use of the solTx
        vm.prank(bridgeOperator);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);

        //second transaction after the first one 
        vm.expectRevert("Transaction already processed");
        vm.prank(bridgeOperator);
        cwsol.mint(user1,MINT_AMOUNT, SOLANA_TX_HASH);
    }


    function test_RevertMintExceedsDailyLimit() public {
        bytes32 txHash1 = keccak256("tx1");
        bytes32 txHash2 = keccak256("tx2");
        
        // Mint maximum amount for the day
        vm.prank(bridgeOperator);
        cwsol.mint(user1, 1000 * 10**9, txHash1);
        
        // Try to mint more on same day
        vm.expectRevert("daily mint exceeded");
        vm.prank(bridgeOperator);
        cwsol.mint(user2, 1 * 10**9, txHash2);
    }

    // =====================
    // BURNING TESTS
    // =====================
    
    function test_BurnSuccess() public {
        // First mint some tokens
        vm.prank(bridgeOperator);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);
        
        // Then burn them
        vm.prank(user1);
        cwsol.burn(MINT_AMOUNT, SOLANA_ADDRESS);
        
        assertEq(cwsol.balanceOf(user1), 0);
    }
    
    function test_BurnEmitsEvent() public {
        // First mint some tokens
        vm.prank(bridgeOperator);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);
        
        // Expect burn event
        vm.expectEmit(true, false, false, true);
        emit CWSol.Burned(user1, MINT_AMOUNT, SOLANA_ADDRESS);
        
        vm.prank(user1);
        cwsol.burn(MINT_AMOUNT, SOLANA_ADDRESS);
    }
    
    function test_RevertBurnBelowMinimum() public {
        vm.prank(bridgeOperator);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);
        
        vm.expectRevert("Amount below minimuim burn");
        vm.prank(user1);
        cwsol.burn(100, SOLANA_ADDRESS); // Below 0.001 SOL minimum
    }
    
    function test_RevertBurnZeroAmount() public {
        vm.prank(bridgeOperator);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);
        
        vm.expectRevert("Amount below minimuim burn");
        vm.prank(user1);
        cwsol.burn(0, SOLANA_ADDRESS);
    }
    
    function test_RevertBurnInvalidSolanaAddress() public {
        vm.prank(bridgeOperator);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);
        
        vm.expectRevert("invalid address");
        vm.prank(user1);
        cwsol.burn(MINT_AMOUNT, "short");
    }
    
    function test_RevertBurnInsufficientBalance() public {
        vm.expectRevert("Insufficient amount");
        vm.prank(user1);
        cwsol.burn(MINT_AMOUNT, SOLANA_ADDRESS);
    }



    // =====================
    // PAUSE FUNCTIONALITY TESTS
    // =====================
    
    function test_PauseSuccess() public {
        vm.prank(owner);
        cwsol.pause();
        
        assertTrue(cwsol.paused());
    }
    
    function test_RevertMintWhenPaused() public {
        vm.prank(owner);
        cwsol.pause();
        
        vm.expectRevert();
        vm.prank(bridgeOperator);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);
    }
    
    function test_RevertBurnWhenPaused() public {
        // First mint and then pause
        vm.prank(bridgeOperator);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);
        
        vm.prank(owner);
        cwsol.pause();
        
        
        vm.expectRevert();
        vm.prank(user1);
        cwsol.burn(MINT_AMOUNT, SOLANA_ADDRESS);
    }
    
    function test_UnpauseSuccess() public {
        vm.prank(owner);
        cwsol.pause();
        
        vm.prank(owner);
        cwsol.unpause();
        
        assertFalse(cwsol.paused());
        
        // Should be able to mint again
        vm.prank(bridgeOperator);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);
    }



    // =====================
    // ADMIN FUNCTION TESTS
    // =====================
    
    function test_UpdateBridgeOperatorSuccess() public {
        address newOperator = makeAddr("newOperator");
        
        vm.expectEmit(true, true, false, true);
        emit CWSol.BridgeOperatorUpdated(bridgeOperator, newOperator);
        
        vm.prank(owner);
        cwsol.updateBridgeOperator(newOperator);
        
        assertEq(cwsol.bridgeOperator(), newOperator);
    }
    
    function test_RevertUpdateBridgeOperatorZeroAddress() public {
        vm.expectRevert("Invalide operator address");
        vm.prank(owner);
        cwsol.updateBridgeOperator(address(0));
    }
    
    function test_RevertUpdateBridgeOperatorNotOwner() public {
        address newOperator = makeAddr("newOperator");
        
        vm.expectRevert(abi.encodeWithSignature("OwnableUnauthorizedAccount(address)", user1));
        vm.prank(user1);
        cwsol.updateBridgeOperator(newOperator);
    }



    


     // =====================
    // VIEW FUNCTION TESTS
    // =====================
    
    function test_GetCurrentDay() public view {
        uint256 expectedDay = block.timestamp / 1 days;
        assertEq(cwsol.getCurrentDay(), expectedDay);
    }
    
    function test_GetTodayMintAmount() public {
        vm.prank(bridgeOperator);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);
        
        assertEq(cwsol.getTodayMintAmount(), MINT_AMOUNT);
    }
    
    function test_GetRemainingDailyMintLimit() public {
        uint256 dailyLimit = 1000 * 10**9; // 1000 SOL
        assertEq(cwsol.getRemainingDailyMintLimit(), dailyLimit);
        
        vm.prank(bridgeOperator);
        cwsol.mint(user1, MINT_AMOUNT, SOLANA_TX_HASH);
        
        assertEq(cwsol.getRemainingDailyMintLimit(), dailyLimit - MINT_AMOUNT);
    }
    
}

