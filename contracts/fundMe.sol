//SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
//1.给合约转账的函数
//2.记录投资人并查看
//3.在锁定期内 达到目标值生产商人可以提款
//4.没有到达目标值投资人可以锁定期过后退款
contract FundMe {
    //记录投资者
    mapping(address => uint256) public fundersToAmount;
    //最小投资数最小对视10美元(约定的方式 防止小数点的出现)
    uint256 constant MIN_VALU = 10 * 10 ** 18;
    //目标筹款
    uint256 constant TARGET = 10 * 10 ** 18;
    //测试网价格源头
    AggregatorV3Interface internal dataFeed;
    //是否提款
    bool getfundSuccess = false;
    //owner 合约的部署人
    address public owner;
    //合约部署时间
    uint256 delploymantTimestamp;
    //锁的时间(秒)
    uint256 lockTime;

    constructor(uint256 _lockTime) {
        dataFeed = AggregatorV3Interface(
            0x694AA1769357215DE4FAC081bf1f309aDC325306
        );
        //合约部署人
        owner = msg.sender;
        //合约部署时间
        delploymantTimestamp = block.timestamp;
        //锁的时间
        lockTime = _lockTime;
    }
    //转账函数
    function Fund() external payable {
        //在窗口期内才能投资
        require(
            block.timestamp < delploymantTimestamp + lockTime,
            "windows is closed"
        );
        //检查投资金额是否小于最小金额
        //这里要转换一下1eth=多少usd msg.value是eth
        require(converEthToUsd(msg.value) > MIN_VALU, "send more ETH");
        //检查是否在投资期内
        //记录投资人
        fundersToAmount[msg.sender] = msg.value;
    }
    /**
     * @dev 获取 Chainlink 价格预言机的最新 ETH/USD 价格
     * @return 返回 ETH 的美元价格（8位小数精度）
     */
    function getChainlinkDataFeedLatestAnswer() public view returns (int) {
        // 调用 Chainlink 预言机获取最新价格数据
        // prettier-ignore
        (
            /* uint80 roundID */,        // 轮次ID（未使用）
            int answer,                   // ETH/USD 价格（8位小数）
            /*uint startedAt*/,           // 开始时间（未使用）
            /*uint timeStamp*/,           // 更新时间（未使用）
            /*uint80 answeredInRound*/    // 回答轮次（未使用）
        ) = dataFeed.latestRoundData();
        return answer;
    }
    //eth转化美元的函数
    function converEthToUsd(uint256 Amount) internal view returns (uint256) {
        //获取eth价格需要通过预言机获取链下数据
        //10**8
        uint256 Ethprice = uint256(getChainlinkDataFeedLatestAnswer());
        return (Amount * Ethprice) / 10 ** 8;
    }
    //达到目标值生产商可以提款
    function getFund() external onlyOwner windowClosed {
        //只有owner才能提款
        //是否在锁定期后
        //当前余额大于等于目标值
        require(
            converEthToUsd(address(this).balance) > TARGET,
            "Target is not readched"
        );
        bool success;
        (success, ) = payable(msg.sender).call{value: address(this).balance}(
            ""
        );
        require(success, "tranfer tx failed");
        //清空当前投资者余额
        fundersToAmount[msg.sender] = 0;
        //标记生产商已提款
        getfundSuccess = true;
    }
    //没有达到目标值可以退款
    function reFund() external windowClosed {
        //过了锁定期
        //是否达到目标值
        require(address(this).balance < TARGET, "Target is reached");
        //投资者在合约中是否有投资记录
        require(fundersToAmount[msg.sender] != 0, "there is not fund for you");
        //退款
        bool success;
        (success, ) = payable(msg.sender).call{value: fundersToAmount[msg.sender]}(
            ""
        );
        require(success, "transfer tx failed");
        //清空合约里投资人记录
        fundersToAmount[msg.sender] = 0;
    }
    modifier onlyOwner() {
        require(
            msg.sender == owner,
            "this is function can only be called by owner"
        );
        //继续执行函数题
        _;
    }
    //修时期
    modifier windowClosed() {
        require(
            block.timestamp > lockTime + delploymantTimestamp,
            "windows is not closed"
        );
        _;
    }
}
