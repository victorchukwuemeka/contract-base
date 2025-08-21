// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;


import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title CWSol - Crossbridge Wrapped SOL
 * @author victor
 * @notice 
 * @dev Wrapped SOL token for Base network with security enhancements
 */
contract CWSol is ERC20,Ownable, Pausable, ReentrancyGuard{
      
    // Constants for daily mint 
    uint256 public constant MAX_MINT_AMOUNT = 1000 * 10**9; // 1K SOL max per mint
    uint256 public constant MIN_BURN_AMOUNT = 10**6; // 0.001 SOL minimum burn
    uint256 public constant DAILY_MINT_LIMIT = 1000 * 10**9; // 1K SOL daily limit

    // State Variables
    mapping(bytes32 => bool) public processedTxs;
    
    mapping(uint256 => uint256) public dailyMintAmount;
    address public bridgeOperator;


    // Events
    event Minted(address indexed to, uint256 amount, bytes32 solanaTxHash);
    event Burned(address indexed user, uint256 amount, string solanaAddress);
    event BridgeOperatorUpdated(address indexed oldOperator, address indexed newOperator);
    
    //modifiers
    modifier onlyBridgeOperator() {
        require(msg.sender  ==  bridgeOperator, "Only bridge Operator ");
        _;
    }
    modifier validSolanaAddress(string calldata solanaAddress) {
        require(bytes(solanaAddress).length >= 32 && bytes(solanaAddress).length <= 44,"invalid address");
        _;
    }


    // Constructor
    constructor(address initialOwner, address _bridgeOperator) 
        ERC20("Crossbridge Wrapped SOL", "CWSol") 
        Ownable(initialOwner) 
    {
        require(_bridgeOperator != address(0), "invalide bridge operator");
        bridgeOperator = _bridgeOperator;
    }
    
    //overide the  ERC20 from 18 decimal to 9
    function decimals()public pure override returns(uint8){
        return 9;
    }

    //get the day for the limit 
    function getCurrentDay() public view returns(uint256) {
        return block.timestamp / 1 days;
    }



    function mint(address to, uint256 amount, bytes32 solanaTxHash)
    public 
    onlyBridgeOperator 
    whenNotPaused 
    nonReentrant
    {   
        //input validations 
        require(to !=  address(0), "can't mint to zero address");
        require(amount > 0, "amount must be greather than zero");
        require(amount <= MAX_MINT_AMOUNT , "amount maximuim per mint ");
        require(!processedTxs[solanaTxHash],"Transaction already processed");

        //check daily limit .
        uint256 currentDay = getCurrentDay();
        require(dailyMintAmount[currentDay] + amount <= DAILY_MINT_LIMIT, "daily mint exceeded");

        processedTxs[solanaTxHash] = true;
        dailyMintAmount[currentDay] += amount;

        _mint(to,amount);

        emit Minted(to, amount, solanaTxHash);
    }

    
    function burn(uint256 amount, string calldata solanaAddress)
    public
    whenNotPaused 
    nonReentrant 
    validSolanaAddress(solanaAddress)
    {
        require(amount >= MIN_BURN_AMOUNT, "Amount below minimuim burn");
        require(amount > 0, "amount must be positive ");
        require(balanceOf(msg.sender) >= amount, "Insufficient amount");

        _burn(msg.sender, amount);
        emit Burned(msg.sender, amount,solanaAddress);

    }

    //admin function
    function updateBridgeOperator(address newOperator)external onlyOwner{
        require(newOperator !=  address(0), 'Invalide operator address');
        address oldOperator = bridgeOperator;
        bridgeOperator = newOperator;
        emit BridgeOperatorUpdated(oldOperator, newOperator);

    }

    function pause()external onlyOwner{
        _pause();
    }

    function unpause()external onlyOwner{
        _unpause();
    }


    function getDailyMintAmount(uint256 day) external view returns (uint256) {
        return dailyMintAmount[day];
    }

    function getTodayMintAmount() external view returns (uint256) {
        return dailyMintAmount[getCurrentDay()];
    }

    function getRemainingDailyMintLimit() external view returns (uint256) {
        uint256 todayAmount = dailyMintAmount[getCurrentDay()];
        if (todayAmount >= DAILY_MINT_LIMIT) {
            return 0;
        }
        return DAILY_MINT_LIMIT - todayAmount;
    }
}