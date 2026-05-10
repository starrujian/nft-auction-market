import { expect } from "chai";
import hre from "hardhat";

describe("NFT Auction Market Tests", function () {
  let auctionMarket: any;
  let owner: any;
  let addr1: any;

  beforeEach(async function () {
    [owner, addr1] = await hre.ethers.getSigners();
    
    // 使用合法的全小写/校验和地址
    const ETH_USD_FEED = "0x694AA1769357215DE4FAC081bf1f309aDC325306";
    const MOCK_ERC20 = "0x779877a7b0d9e8603169ddbd7836e478b4624789";
    const LINK_USD_FEED = "0xc59e3633ba150d7394a4f6bcbe5b59d0be2ceaa8";

    const AuctionMarket = await hre.ethers.getContractFactory("AuctionMarket");
    
    auctionMarket = await hre.upgrades.deployProxy(AuctionMarket, [ETH_USD_FEED, MOCK_ERC20, LINK_USD_FEED], { 
      kind: 'uups',
      initializer: 'initialize'
    });
    
    // 兼容 ethers v5 和 v6
    if (auctionMarket.waitForDeployment) {
      await auctionMarket.waitForDeployment();
    } else {
      await auctionMarket.deployed();
    }
  });

  it("Should deploy and set the correct owner", async function () {
    let contractOwner;
    try {
        contractOwner = await auctionMarket.owner();
    } catch {
        contractOwner = await auctionMarket.getOwner();
    }
    expect(contractOwner).to.equal(owner.address);
  });

  it("Should correctly initialize Price Feed addresses", async function () {
    const ethFeed = await auctionMarket.ethPriceFeed();
    expect(ethFeed.toLowerCase()).to.equal("0x694AA1769357215DE4FAC081bf1f309aDC325306".toLowerCase());
  });

  it("Should prevent bidding before auction creation", async function () {
    // 采用原生 try/catch 捕获异常，彻底告别依赖问题
    let txFailed = false;
    try {
      // 尝试对不存在的拍卖出价 1 ETH
      await auctionMarket.connect(addr1).bidWithETH(1, { value: hre.ethers.parseEther("1.0") });
    } catch (error: any) {
      txFailed = true;
      // 验证合约是否正确抛出了 "Auction ended" 的拦截信息
      expect(error.message).to.include("Auction ended");
    }
    // 断言交易必须失败
    expect(txFailed).to.be.true;
  });
});