// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/security/ReentrancyGuardUpgradeable.sol";
import {IERC721} from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./PriceConverter.sol";

contract AuctionMarket is UUPSUpgradeable, OwnableUpgradeable, ReentrancyGuardUpgradeable {
    using PriceConverter for uint256;

    struct Auction {
        address seller;
        uint256 nftId;
        uint256 highestBidAmount;
        address highestBidToken; // address(0) 表示使用 ETH 出价
        address highestBidder;
        uint256 endTime;
        bool active;
    }

    mapping(uint256 => Auction) public auctions;
    
    // 退款映射：用户地址 => (代币地址 => 待退款金额)
    // address(0) 代表 ETH 待退款
    mapping(address => mapping(address => uint256)) public pendingReturns;
    
    address public ethPriceFeed;
    address public acceptedERC20;    // 允许的 ERC20 代币 (例如 USDT)
    address public erc20PriceFeed;   // 该代币的 Chainlink 喂价

    event AuctionCreated(uint256 nftId, uint256 endTime);
    event NewBid(uint256 nftId, address bidder, uint256 amountUSD, address tokenUsed);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    // 初始化时传入 ETH 喂价、允许的代币地址、代币喂价
    function initialize(address _ethPriceFeed, address _acceptedERC20, address _erc20PriceFeed) public initializer {
        __Ownable_init();
        __UUPSUpgradeable_init();
        __ReentrancyGuard_init();
        ethPriceFeed = _ethPriceFeed;
        acceptedERC20 = _acceptedERC20;
        erc20PriceFeed = _erc20PriceFeed;
    }

    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}

    function createAuction(address nftAddress, uint256 nftId, uint256 duration) external {
        IERC721(nftAddress).transferFrom(msg.sender, address(this), nftId);
        
        auctions[nftId] = Auction({
            seller: msg.sender,
            nftId: nftId,
            highestBidAmount: 0,
            highestBidToken: address(0),
            highestBidder: address(0),
            endTime: block.timestamp + duration,
            active: true
        });
        emit AuctionCreated(nftId, block.timestamp + duration);
    }

    // 处理内部出价逻辑 (转换为 USD 进行对比)
    function _processBid(uint256 nftId, uint256 amount, address tokenAddress, address priceFeed) internal {
        Auction storage auction = auctions[nftId];
        require(block.timestamp < auction.endTime, "Auction ended");
        
        uint256 bidValueUSD = amount.getConversionValue(priceFeed);
        
        uint256 currentHighestUSD = 0;
        if (auction.highestBidAmount > 0) {
            address currentFeed = auction.highestBidToken == address(0) ? ethPriceFeed : erc20PriceFeed;
            currentHighestUSD = auction.highestBidAmount.getConversionValue(currentFeed);
        }

        require(bidValueUSD > currentHighestUSD, "Bid not high enough in USD");

        // 记录前一个人的退款
        if (auction.highestBidder != address(0)) {
            pendingReturns[auction.highestBidder][auction.highestBidToken] += auction.highestBidAmount;
        }

        auction.highestBidder = msg.sender;
        auction.highestBidAmount = amount;
        auction.highestBidToken = tokenAddress;
        
        emit NewBid(nftId, msg.sender, bidValueUSD, tokenAddress);
    }

    // 使用 ETH 出价
    function bidWithETH(uint256 nftId) external payable nonReentrant {
        _processBid(nftId, msg.value, address(0), ethPriceFeed);
    }

    // 使用 ERC20 代币出价
    function bidWithERC20(uint256 nftId, uint256 amount) external nonReentrant {
        require(acceptedERC20 != address(0), "ERC20 not supported");
        IERC20(acceptedERC20).transferFrom(msg.sender, address(this), amount);
        _processBid(nftId, amount, acceptedERC20, erc20PriceFeed);
    }

    // 用户提取退款
    function withdraw(address tokenAddress) external nonReentrant {
        uint256 amount = pendingReturns[msg.sender][tokenAddress];
        require(amount > 0, "Nothing to withdraw");
        pendingReturns[msg.sender][tokenAddress] = 0;

        if (tokenAddress == address(0)) {
            payable(msg.sender).transfer(amount);
        } else {
            IERC20(tokenAddress).transfer(msg.sender, amount);
        }
    }

    // 结束拍卖
    function endAuction(address nftAddress, uint256 nftId) external {
        Auction storage auction = auctions[nftId];
        require(block.timestamp >= auction.endTime, "Not finished");
        require(auction.active, "Already closed");

        auction.active = false;
        if (auction.highestBidder != address(0)) {
            IERC721(nftAddress).transferFrom(address(this), auction.highestBidder, nftId);
            
            // 将资金打给卖家
            if (auction.highestBidToken == address(0)) {
                payable(auction.seller).transfer(auction.highestBidAmount);
            } else {
                IERC20(auction.highestBidToken).transfer(auction.seller, auction.highestBidAmount);
            }
        } else {
            IERC721(nftAddress).transferFrom(address(this), auction.seller, nftId);
        }
    }
}