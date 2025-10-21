// SPDX-License-Identifier: UNLICENSED
// pragma solidity ^0.8.13;
pragma solidity ^0.8.19;

import {Test, console, console2} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {Raffle} from "../../src/Raffle.sol";
import {DeployRaffle} from "script/DeployRaffle.s.sol";
import {HelperConfig} from "script/HelperConfig.s.sol";
import {VRFCoordinatorV2Mock} from "chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2Mock.sol";

contract RaffleTest is Test {
    event EnteredRaffle(address indexed player);

    Raffle public raffle;
    HelperConfig public helperConfig;

    uint256 entranceFee;
    uint256 interval;
    address vrfCoordinator;
    bytes32 gasLane;
    uint32 callbackGasLimit;
    uint256 subscriptionId;
    uint256 deployerKey;

    address PLAYER = makeAddr("player");
    uint256 STARTING_PLAYER_BALANCE = 10 ether;

    modifier m_raffleEntredAndTimePassed() {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        _;
    }

    modifier skipFork() {
        if (block.chainid != 31337) {
            return;
        }
        _;
    }

    function setUp() external {
        DeployRaffle deployer = new DeployRaffle();
        (raffle, helperConfig) = deployer.deployContract();

        HelperConfig.NetworkConfig memory config = helperConfig.getConfig();

        entranceFee = config.entranceFee;
        interval = config.interval;
        vrfCoordinator = config.vrfCoordinator;
        gasLane = config.gasLane;
        callbackGasLimit = config.callbackGasLimit;
        subscriptionId = config.subscriptionId;
        deployerKey = config.deployerKey;

        vm.deal(PLAYER, STARTING_PLAYER_BALANCE);
    }

    function testRaffleInitializesInOpenState() public view {
        // assertEq(uint256(raffle.getRaffleState()), 0);
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
    }

    function testRaffleRevertsWHenYouDontPayEnough() public {
        // Arrange
        vm.prank(PLAYER);
        // Act / Assert
        vm.expectRevert(Raffle.Raffle__NotEnoughEthSent.selector);
        // raffle.enterRaffle();
        raffle.enterRaffle{value: entranceFee - 0.01 ether}();
    }

    function test_EntranceFee() public view {
        assertEq(entranceFee, 0.01 ether);
    }

    function test_RaffleRecordsPlayerWhenTheyPayEnough() public {
        // Arrange
        vm.prank(PLAYER);
        // Act
        raffle.enterRaffle{value: entranceFee}();
        // Assert
        address playerRecorded = raffle.getPlayer(0);
        assertEq(playerRecorded, PLAYER);
    }

    function test_EmitEventsOnEnter() public {
        vm.expectEmit(true, false, false, false, address(raffle));
        emit EnteredRaffle(PLAYER);
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
    }

    function test_CheckUpkeepReturnsFalseIfNoPlayers() public view {
        (bool upkeepNeeded, ) = raffle.checkUpkeep("");
        assertEq(upkeepNeeded, false);
    }

    function testCheckUpkeepReturnsFalseIfNotEnoughTimePassed() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        (bool upkeepNeeded, ) = raffle.checkUpkeep("");
        assertEq(upkeepNeeded, false);
    }

    //////////////  CHECK UPKEEP  /////////////////
    function test_CheckUpkeepReturnsTrueIfAllCheckPasses() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();

        // move time forward and mine a block
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);

        (bool upkeepNeeded, ) = raffle.checkUpkeep("");
        assertEq(upkeepNeeded, true);
    }

    function test_CheckUpKeepReturnsFalseIfAllButNoBalance() public {
        //Arrange/Act
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}(); // raffle has player
        vm.warp(block.timestamp + interval + 1); // For Enough Time to pass
        vm.roll(block.number + 1);
        //Call Withdraw contract balance
        vm.prank(raffle.getOwner());
        raffle.withDraw();
        console2.log("Raffle Balance", address(raffle).balance);
        (bool upkeepNeeded, ) = raffle.checkUpkeep("");

        //Assert
        assertEq(upkeepNeeded, false);
    }

    // function test_CheckUpKeepReturnsFalseIfNoBalance() public {
    //     vm.warp(block.timestamp + interval + 1); // For Enough Time to pass
    //     vm.roll(block.number + 1);

    //     (bool upkeepNeeded, ) = raffle.checkUpkeep("");
    //     assert(!upkeepNeeded);
    // }

    function testDontAllowPlayersToEnterWhileRaffleIsCalculating() public {
        // Arrange
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        raffle.performUpkeep("");

        // Act / Assert
        vm.expectRevert(Raffle.Raffle__RaffleNotOpen.selector);
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
    }

    function testRaffleReturnsFalseIfIsntOpen() public {
        // Arrange
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        raffle.performUpkeep("");

        //Act
        (bool upKeepNeeded, ) = raffle.checkUpkeep("");
        //Assert
        assert(!upKeepNeeded);
    }

    ////////////// PERFORM UPKEEP /////////////////
    function testPerformUpkeepCanOnlyRunIfCheckUpkeepIsTrue()
        public
        m_raffleEntredAndTimePassed
    {
        //Act/ Assert
        raffle.performUpkeep(""); // If this fails the whole test will fail
    }

    function testPerformUpkeepRevertsIfCheckUpkeepIsFalse() public {
        //Arrange
        uint256 currentBalance = 0;
        uint256 numPlayers = 0;
        Raffle.RaffleState rState = raffle.getRaffleState();

        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        currentBalance += entranceFee;
        numPlayers += 1;

        //Act/Assert
        vm.expectRevert(
            abi.encodeWithSelector(
                Raffle.Raffle__UpkeepNotNeeded.selector,
                currentBalance,
                numPlayers,
                uint256(rState)
            )
        );
        raffle.performUpkeep("");

        //what if we need to get data from emitted events in our test ?
        //Guess what ? There's a cheatcode for that
        //vm.recordLogs
        //Tells the VM to start recording all the emitted events. To access them, use getRecordedLogs.
    }

    function testPerformUpkeepUpdateRaffleStateAndEmitsRequestId()
        public
        m_raffleEntredAndTimePassed
    {
        vm.recordLogs();
        raffle.performUpkeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        // Assert
        Raffle.RaffleState raffleState = raffle.getRaffleState();
        // requestId = raffle.getLastRequestId();
        assert(uint256(requestId) > 0); //here we tyecasted this byte32 to uint256
        assert(uint256(raffleState) == 1); // 0 = open, 1 = calculating
    }

    function testFulfillRandomWordsCanOnlyBeCalledAfterPerformUpkeep(
        uint256 randomRequestId
    ) public m_raffleEntredAndTimePassed skipFork {
        // Arrange
        // Act / Assert
        vm.expectRevert("nonexistent request");
        // vm.mockCall could be used here...
        VRFCoordinatorV2Mock(vrfCoordinator).fulfillRandomWords(
            randomRequestId,
            address(raffle)
        );
    }

    function testFullfillRandomWordsPicksWinnerResetAndSendMoney()
        public
        m_raffleEntredAndTimePassed
        skipFork
    {
        //Arrange
        uint256 additionalEntrance = 3; // 4 people total
        uint256 startingIndex = 1;
        address expectedWinner = address(1);

        for (uint256 i = startingIndex; i <= additionalEntrance; i++) {
            address newPlayer = address(uint160(i));
            hoax(newPlayer, STARTING_PLAYER_BALANCE);
            raffle.enterRaffle{value: entranceFee}();
        }
        uint256 startingTimeStamp = raffle.getLastTimeStamp();
        uint256 winnerStatingBalance = expectedWinner.balance;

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

        //Assert
        address recentWinner = raffle.getRecentWinner();
        Raffle.RaffleState raffleState = raffle.getRaffleState();
        uint256 winnerBalance = recentWinner.balance;
        uint256 playersLength = raffle.getNumberOfPlayers();
        uint256 endingTimeStamp = raffle.getLastTimeStamp();
        uint256 prize = entranceFee * (additionalEntrance + 1);

        assertEq(recentWinner, expectedWinner);
        assert(raffleState == Raffle.RaffleState.OPEN); //or assert(uint256(raffleState) == 0);
        assertEq(winnerBalance, (prize + winnerStatingBalance));
        assertEq(playersLength, 0);
        assert(endingTimeStamp > startingTimeStamp);
    }
}
