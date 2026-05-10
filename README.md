# Web3 大作业：去中心化 NFT 拍卖市场 (NFT Auction Market)

## 📌 项目概述
本项目是一个基于 Hardhat 框架开发的去中心化 NFT 拍卖市场。允许用户上架 ERC721 标准的 NFT 进行拍卖，并支持竞拍者使用以太坊 (ETH) 或 ERC20 代币进行出价。

核心亮点在于集成了 **Chainlink Price Feeds** 预言机，将不同加密资产的价值统一转换为美元 (USD) 进行公平比对；同时合约采用了 **UUPS 可升级架构**，确保未来逻辑的平滑升级。

## ✨ 核心功能实现

1. **NFT 资产标准支持**：
   - 包含符合 OpenZeppelin 标准的 `MyNFT.sol`，支持 NFT 的铸造 (`mint`) 与安全转移。
2. **双币种竞拍机制**：
   - 支持调用 `bidWithETH` 和 `bidWithERC20`。
   - 采用安全的**提款模式 (Pull over Push)**，失败的竞拍者需自行调用 `withdraw` 领回资产，防止重入攻击和 DoS 攻击。
3. **Chainlink 预言机集成**：
   - 使用 `AggregatorV3Interface` 获取实时汇率。
   - 自动处理底层精度差异 (ETH 18位 / Chainlink 8位)，统一换算对比。
4. **UUPS 代理升级模式**：
   - 使用 Transparent / UUPS 架构分离了逻辑合约与代理合约。
   - 支持逻辑迭代而不改变原有存储状态与合约地址。

## 🛠️ 技术栈与依赖
- **框架**: Hardhat & TypeScript
- **智能合约库**: OpenZeppelin Contracts v4.9.3 (Upgradeable)
- **预言机**: Chainlink Contracts
- **测试框架**: Ethers.js & Chai

## 🚀 部署与运行步骤

### 1. 环境配置
安装依赖包：
```bash
npm install