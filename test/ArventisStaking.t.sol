// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/ArventisStaking.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

// Minimal Mock ERC20 Token for Testing
contract MockERC20 is ERC20 {
    constructor(string memory name, string memory symbol) ERC20(name, symbol) {}
    
    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

contract ArventisStakingTest is Test {
    ArventisStaking public stakingContract;
    MockERC20 public stakingToken;
    MockERC20 public rewardToken;

    address public owner = address(0x1);
    address public user = address(0x2);
    
    uint256 public constant INITIAL_USER_BALANCE = 1000 ether;
    uint256 public constant REWARD_POOL_FUND = 5000 ether;

    function setUp() public {
        // Deploy tokens and staking contract as owner
        vm.startPrank(owner);
        stakingToken = new MockERC20("Staking Token", "STK");
        rewardToken = new MockERC20("Reward Token", "RWD");
        stakingContract = new ArventisStaking(address(stakingToken), address(rewardToken));
        vm.stopPrank();

        // Setup initial token distributions
        stakingToken.mint(user, INITIAL_USER_BALANCE);
        
        // Fund the contract with reward tokens to clear liquidity for testing
        rewardToken.mint(address(stakingContract), REWARD_POOL_FUND);
    }

    function test_SuccessfulStake() public {
        vm.startPrank(user);
        stakingToken.approve(address(stakingContract), 100 ether);
        
        // Stake with a 30-day lock period
        stakingContract.stake(100 ether, 30 days);
        vm.stopPrank();

        (uint256 amount, , uint256 lockDuration, uint256 multiplier, bool isActive) = stakingContract.userStakes(user, 0);
        
        assertEq(amount, 100 ether);
        assertEq(lockDuration, 30 days);
        assertEq(multiplier, 120); // 1.2x multiplier checked
        assertTrue(isActive);
    }

    function test_RevertOnZeroAmountStake() public {
        vm.startPrank(user);
        vm.expectRevert(ArventisStaking.AmountMustBeGreaterThanZero.selector);
        stakingContract.stake(0, 0);
        vm.stopPrank();
    }

    function test_DecoupledWithdrawAndClaim() public {
        uint256 stakeAmount = 100 ether;

        vm.startPrank(user);
        stakingToken.approve(address(stakingContract), stakeAmount);
        stakingContract.stake(stakeAmount, 0); // Flexible lock duration
        vm.stopPrank();

        // Fast-forward blockchain time by 10 days
        vm.warp(block.timestamp + 10 days);

        // Withdraw principal
        vm.startPrank(user);
        stakingContract.withdraw(0);
        
        // Assert principal returned, but rewards are inside internal mapping
        assertEq(stakingToken.balanceOf(user), INITIAL_USER_BALANCE);
        uint256 accruedReward = stakingContract.accumulatedRewards(user);
        assertTrue(accruedReward > 0);

        // Claim rewards safely
        stakingContract.claimRewards();
        vm.stopPrank();

        assertEq(rewardToken.balanceOf(user), accruedReward);
    }

    function test_RevertOnEarlyWithdrawal() public {
        vm.startPrank(user);
        stakingToken.approve(address(stakingContract), 100 ether);
        stakingContract.stake(100 ether, 90 days);

        // Try to withdraw immediately before 90 days expiration
        vm.expectRevert(ArventisStaking.StakeStillLocked.selector);
        stakingContract.withdraw(0);
        vm.stopPrank();
    }

    function test_EmergencyPauseControl() public {
        vm.prank(owner);
        stakingContract.pause();

        vm.startPrank(user);
        stakingToken.approve(address(stakingContract), 100 ether);
        
        // Staking should fail when protocol is paused
        vm.expectRevert(Pausable.EnforcedPause.selector);
        stakingContract.stake(100 ether, 0);
        vm.stopPrank();
    }
}