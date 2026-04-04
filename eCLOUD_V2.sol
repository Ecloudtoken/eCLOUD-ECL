// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@chainlink/contracts/src/v0.8/interfaces/AggregatorV3Interface.sol";

contract Ecloud is ERC20, Ownable {
    // Maximum Supply increased by 10x: 41.540.000.000
    uint256 public constant MAX_SUPPLY = 41_540_000_000 * 10**6;
    uint8 public constant TOKEN_DECIMALS = 6;
    
    AggregatorV3Interface public priceFeed;
    address public collateralManager;

    event CollateralVerified(address indexed user, uint256 eurAmount, uint256 tokensMinted);
    event PriceFeedUpdated(address indexed newPriceFeed);

    constructor(address _priceFeed) ERC20("Ecloud", "ECL") Ownable(msg.sender) {
        require(_priceFeed != address(0), "Invalid oracle");
        priceFeed = AggregatorV3Interface(_priceFeed);
        
        // REQUESTED CORRECTION: Emits the initial 4.154B directly to whoever does the deploy (Owner)
        uint256 initialMint = 4_154_000_000 * 10**6;
        _mint(msg.sender, initialMint);
    }

    function decimals() public pure override returns (uint8) {
    return TOKEN_DECIMALS;
}
    function setCollateralManager(address _manager) public onlyOwner {
        collateralManager = _manager;
    }

    function setPriceFeed(address _priceFeed) public onlyOwner {
        priceFeed = AggregatorV3Interface(_priceFeed);
        emit PriceFeedUpdated(_priceFeed);
    }

    // Query the EUR/USD price on Chainlink
    function getLatestPrice() public view returns (int256 price, uint256 updatedAt) {
        (, price,, updatedAt,) = priceFeed.latestRoundData();
        require(price > 0, "Invalid price");
        require(block.timestamp - updatedAt < 1 hours, "Price outdated");
    }

    // Calculate the value of any amount of ECL in Dollars
    function getValueInUSD(uint256 eclAmount) public view returns (uint256) {
        (int256 price,) = getLatestPrice();
        // Converte escala: (ECL 6 dec * Preço 8 dec) / 10^8 = Result with 6 decimals (USDT)
        return (uint256(price) * eclAmount) / 1e8;
    }

    // Returns the value of the entire circulating supply in Dollars
    function getTotalSupplyValueInUSD() public view returns (uint256) {
        return getValueInUSD(totalSupply());
    }

    // Allows minting new tokens if new collateral is provided (Owner or Manager)
    function mintWithCollateral(address to, uint256 eurAmount) public {
        require(msg.sender == collateralManager || msg.sender == owner(), "Not authorized");
        require(totalSupply() + eurAmount <= MAX_SUPPLY, "Maximum limit exceeded");
        _mint(to, eurAmount);
        emit CollateralVerified(to, eurAmount, eurAmount);
    }

    // Allows burning tokens (important for collateral redemptions)
    function burn(uint256 amount) public {
        _burn(msg.sender, amount);
    }
}
