// SPDX-License-Identifier: UNLICENSED
// pragma solidity ^0.8.13;
pragma solidity ^0.8.19;

import {Test, console, console2} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {Raffle} from "../../src/Raffle.sol";
import {DeployRaffle} from "script/DeployRaffle.s.sol";
import {HelperConfig} from "script/HelperConfig.s.sol";
import {VRFCoordinatorV2Mock} from "chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2Mock.sol";

contract RaffleIntegrationTest is Test {
    Raffle public raffle;
    HelperConfig public helperConfig;

    uint256 entranceFee;
    uint256 interval;
    address vrfCoordinator;
    // bytes32 gasLane;
    // uint32 callbackGasLimit;
    // uint256 subscriptionId;
    // uint256 deployerKey;

    uint256 STARTING_PLAYER_BALANCE = 10 ether;
    uint160 STARTING_INDEX = 1;

    modifier m_timePassed() {
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        _;
    }

    function setUp() external {
        DeployRaffle deployer = new DeployRaffle();
        (raffle, helperConfig) = deployer.deployContract();

        HelperConfig.NetworkConfig memory config = helperConfig.getConfig();
        entranceFee = config.entranceFee;
        interval = config.interval;
        vrfCoordinator = config.vrfCoordinator;
    }

    function testUsersCanEnterRaffleWinnerPickedAndPaid() public m_timePassed {
        for (uint160 i = STARTING_INDEX; i <= 4; i++) {
            address playerAddress = address(i);
            hoax(playerAddress, STARTING_PLAYER_BALANCE);
            raffle.enterRaffle{value: entranceFee}();
        }

        uint256 startingTimeStamp = raffle.getLastTimeStamp();
        // uint256 indexOfWinner = randomWords[0] % s_players.length;

        //Act
        vm.recordLogs();
        raffle.performUpkeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        // Pretend to be Chainlink VRF
        VRFCoordinatorV2Mock(vrfCoordinator).fulfillRandomWords(
            uint256(requestId),
            address(raffle)
        );

        //assert
        assertEq(raffle.getNumberOfPlayers(), 0); //should be 0 after reset
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
        assertEq(address(raffle).balance, 0);
    }
}

// FundMe public fundMe;
// DeployFundMe deployFundMe;

// uint256 public constant SEND_VALUE = 0.1 ether;
// uint256 public constant STARTING_USER_BALANCE = 10 ether;

// address alice = makeAddr("alice");

// function setUp() external {
//     deployFundMe = new DeployFundMe();
//     fundMe = deployFundMe.run();
//     vm.deal(alice, STARTING_USER_BALANCE);
// }

// function testUserCanFundAndOwnerWithdraw() public {
//     uint256 preUserBalance = address(alice).balance;
//     uint256 preOwnerBalance = address(fundMe.getOwner()).balance;

//     // Using vm.prank to simulate funding from the USER address
//     vm.prank(alice);
//     fundMe.fund{value: SEND_VALUE}();

//     WithdrawFundMe withdrawFundMe = new WithdrawFundMe();
//     withdrawFundMe.withdrawFundMe(address(fundMe));

//     uint256 afterUserBalance = address(alice).balance;
//     uint256 afterOwnerBalance = address(fundMe.getOwner()).balance;

//     assert(address(fundMe).balance == 0);
//     assertEq(afterUserBalance + SEND_VALUE, preUserBalance);
//     assertEq(preOwnerBalance + SEND_VALUE, afterOwnerBalance);
// }
