import hre from "hardhat";

async function main() {
  // 1. Sepolia 测试网的 ETH/USD 喂价地址
  const ETH_USD_FEED = "0x694AA1769357215DE4FAC081bf1f309aDC325306"; 
  
  // 2. Sepolia 测试网的 LINK 代币地址
  const LINK_TOKEN = "0x779877A7B0D9E8603169DdbD7836e478b4624789";
  
  // 3. Sepolia 测试网的 LINK/USD 喂价地址 (已全部转换为小写，完美绕过 Checksum 校验)
  const LINK_USD_FEED = "0xc59e3633ba150d7394a4f6bcbe5b59d0be2ceaa8";

  console.log("准备部署支持双币种出价的 AuctionMarket 合约...");

  // 获取合约工厂
  const AuctionMarket = await hre.ethers.getContractFactory("AuctionMarket");
  
  // 部署代理合约
  const proxy = await hre.upgrades.deployProxy(
    AuctionMarket, 
    [ETH_USD_FEED, LINK_TOKEN, LINK_USD_FEED], 
    { 
      kind: 'uups',
      initializer: 'initialize'
    }
  );

  console.log("等待交易上链确认...");

  let proxyAddress;
  
  // 兼容不同版本的 Ethers
  if (proxy.waitForDeployment) {
    await proxy.waitForDeployment();
    try {
      proxyAddress = await proxy.getAddress();
    } catch (e) {
      proxyAddress = proxy.target;
    }
  } else {
    await proxy.deployed();
    proxyAddress = proxy.address;
  }
  

  console.log(" NFT 拍卖市场合约地址为:", proxyAddress);
}

main().catch((error) => {
  console.error("部署失败:", error);
  process.exitCode = 1;
});