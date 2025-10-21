// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {Script, console, console2} from "forge-std/Script.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
// import {VRFCoordinatorV2Mock} from "chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2Mock.sol";
import {VRFCoordinatorV2PlusMock} from "chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2PlusMock.sol";
import {CodeConstants} from "./HelperConfig.s.sol";
import {LinkToken} from "../test/mocks/LinkToken.sol";
import {DevOpsTools} from "lib/foundry-devops/src/DevOpsTools.sol";

contract CreateSubscription is Script {
    function createSubscription(
        address vrfCoordinator,
        uint256 deployerKey
    ) public returns (uint256, address) {
        console2.log("creating subscription on chain Id:", block.chainid);
        vm.startBroadcast(deployerKey);
        uint256 subId = VRFCoordinatorV2PlusMock(vrfCoordinator)
            .createSubscription();
        vm.stopBroadcast();

        console2.log("Your Subscription Id is:", subId);
        console.log(
            "Please update your subscription Id in your Helperconfig.s.sol"
        );
        return (subId, vrfCoordinator);
    }

    function createSubscriptionUsingConfig() public returns (uint256, address) {
        HelperConfig helperConfig = new HelperConfig();

        // address vrfCoordinatorV2 = helperConfig
        //     .getConfigByChainId(block.chainid)
        //     .vrfCoordinator;

        address vrfCoordinator = helperConfig.getConfig().vrfCoordinator;
        uint256 deployerKey = helperConfig.getConfig().deployerKey;
        // address account = helperConfig
        //     .getConfigByChainId(block.chainid)
        //     .account;
        // return createSubscription(vrfCoordinatorV2, account);
        return createSubscription(vrfCoordinator, deployerKey);
    }

    function run() external returns (uint256, address) {
        return createSubscriptionUsingConfig();
    }
}

contract FundSubscription is Script, CodeConstants {
    uint96 FUND_AMOUNT = 3 ether; // 3 LINK

    function fundSubscription(
        address vrfCoordinator,
        uint256 subscriptionId,
        address linkToken,
        uint256 deployerKey
    ) public {
        console.log("Funding SubscriptionId:", subscriptionId);
        console.log("Using vrfCoordinator:", vrfCoordinator);
        console.log("On chainId:", block.chainid);

        if (block.chainid == LOCAL_CHAIN_ID) {
            vm.startBroadcast(deployerKey);
            VRFCoordinatorV2PlusMock(vrfCoordinator).fundSubscription(
                subscriptionId,
                FUND_AMOUNT
            );
            vm.stopBroadcast();
        } else {
            vm.startBroadcast(deployerKey);
            LinkToken(linkToken).transferAndCall(
                vrfCoordinator,
                FUND_AMOUNT,
                abi.encode(subscriptionId)
            );
            vm.stopBroadcast();
        }
    }

    function fundSubscriptionUsingConfig() public {
        HelperConfig helperConfig = new HelperConfig();
        address vrfCoordinator = helperConfig.getConfig().vrfCoordinator;
        uint256 subscriptionId = helperConfig.getConfig().subscriptionId;
        address linkToken = helperConfig.getConfig().link;
        uint256 deployerKey = helperConfig.getConfig().deployerKey;

        fundSubscription(
            vrfCoordinator,
            subscriptionId,
            linkToken,
            deployerKey
        );
    }

    function run() public {
        fundSubscriptionUsingConfig();
    }
}

contract AddConsumer is Script {
    function addConsumer(
        address contractToAddVrf,
        address vrfCoordinator,
        uint256 subId,
        uint256 deployerKey
    ) public {
        console.log("Adding consumer contract:", contractToAddVrf);
        console.log("To vrfCoordinator:", vrfCoordinator);
        console2.log("On chainId:", block.chainid);

        vm.startBroadcast(deployerKey);
        VRFCoordinatorV2PlusMock(vrfCoordinator).addConsumer(
            subId,
            contractToAddVrf
        );
        vm.stopBroadcast();
    }

    function addConsumerUsingConfig(address mostRecentlyDeployed) public {
        HelperConfig helperConfig = new HelperConfig();
        address vrfCoordinator = helperConfig.getConfig().vrfCoordinator;
        uint256 subscriptionId = helperConfig.getConfig().subscriptionId;
        uint256 deployerKey = helperConfig.getConfig().deployerKey;

        addConsumer(
            mostRecentlyDeployed,
            vrfCoordinator,
            subscriptionId,
            deployerKey
        );
    }

    function run() external {
        address mostRecentlyDeployed = DevOpsTools.get_most_recent_deployment(
            "Raffle",
            block.chainid
        );
        addConsumerUsingConfig(mostRecentlyDeployed);
    }
}
