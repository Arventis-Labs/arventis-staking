// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";

/**
 * @title ArventisStaking
 * @notice Production-grade staking protocol with time-locks, dynamic rewards, and emergency safety controls.
 * @dev Secure by Practice - Fully auditable and gas-optimized.
 */
contract ArventisStaking is ReentrancyGuard, Pausable {
    // --- Custom Errors ---
    error AmountMustBeGreaterThanZero();
    error InvalidLockDuration();
    error StakeNotFound();
    error StakeStillLocked();
    error TransferFailed();
    error NotOwner();

    // --- State Variables ---
    IERC20 public immutable stakingToken;
    IERC20 public immutable rewardToken;
    address public owner;
    uint256 public rewardRatePerSecond;

    struct StakeInfo {
        uint256 amount;
        uint256 timestamp;
        uint256 lockDuration;
        uint256 multiplier;
        bool isActive;
    }

    mapping(address => StakeInfo[]) public userStakes;
    mapping(address => uint256) public accumulatedRewards;

    // --- Events ---
    event Staked(
        address indexed user, uint256 indexed stakeIndex, uint256 amount, uint256 lockDuration, uint256 multiplier
    );
    event Withdrawn(address indexed user, uint256 indexed stakeIndex, uint256 amount);
    event RewardsClaimed(address indexed user, uint256 amount);
    event RewardRateUpdated(uint256 oldRate, uint256 newRate);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    constructor(address _stakingToken, address _rewardToken) {
        stakingToken = IERC20(_stakingToken);
        rewardToken = IERC20(_rewardToken);
        owner = msg.sender;
        rewardRatePerSecond = 3170979198;
    }

    // --- Administrative Controls ---

    function setRewardRate(uint256 _newRate) external onlyOwner {
        emit RewardRateUpdated(rewardRatePerSecond, _newRate);
        rewardRatePerSecond = _newRate;
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    function transferOwnership(address _newOwner) external onlyOwner {
        if (_newOwner == address(0)) revert TransferFailed();
        emit OwnershipTransferred(owner, _newOwner);
        owner = _newOwner;
    }

    // --- Staking Logic ---

    function stake(uint256 _amount, uint256 _lockDuration) external nonReentrant whenNotPaused {
        if (_amount == 0) revert AmountMustBeGreaterThanZero();

        uint256 multiplier = 100;

        if (_lockDuration == 30 days) {
            multiplier = 120;
        } else if (_lockDuration == 90 days) {
            multiplier = 150;
        } else if (_lockDuration != 0) {
            revert InvalidLockDuration();
        }

        if (!stakingToken.transferFrom(msg.sender, address(this), _amount)) {
            revert TransferFailed();
        }

        userStakes[msg.sender].push(
            StakeInfo({
                amount: _amount,
                timestamp: block.timestamp,
                lockDuration: _lockDuration,
                multiplier: multiplier,
                isActive: true
            })
        );

        emit Staked(msg.sender, userStakes[msg.sender].length - 1, _amount, _lockDuration, multiplier);
    }

    function calculateReward(address _user, uint256 _index) public view returns (uint256) {
        if (_index >= userStakes[_user].length) revert StakeNotFound();
        StakeInfo memory currentStake = userStakes[_user][_index];

        if (!currentStake.isActive) return 0;

        uint256 duration = block.timestamp - currentStake.timestamp;
        uint256 baseReward = (currentStake.amount * duration * rewardRatePerSecond) / 1e18;

        return (baseReward * currentStake.multiplier) / 100;
    }

    function withdraw(uint256 _index) external nonReentrant whenNotPaused {
        if (_index >= userStakes[msg.sender].length) revert StakeNotFound();

        StakeInfo storage currentStake = userStakes[msg.sender][_index];

        if (!currentStake.isActive) revert StakeNotFound();
        if (block.timestamp < currentStake.timestamp + currentStake.lockDuration) revert StakeStillLocked();

        uint256 reward = calculateReward(msg.sender, _index);
        if (reward > 0) {
            accumulatedRewards[msg.sender] += reward;
        }

        uint256 amountToTransfer = currentStake.amount;

        currentStake.isActive = false;
        currentStake.amount = 0;

        if (!stakingToken.transfer(msg.sender, amountToTransfer)) revert TransferFailed();

        emit Withdrawn(msg.sender, _index, amountToTransfer);
    }

    function claimRewards() external nonReentrant whenNotPaused {
        uint256 rewardAmount = accumulatedRewards[msg.sender];
        if (rewardAmount == 0) revert AmountMustBeGreaterThanZero();

        accumulatedRewards[msg.sender] = 0;

        if (!rewardToken.transfer(msg.sender, rewardAmount)) {
            revert TransferFailed();
        }

        emit RewardsClaimed(msg.sender, rewardAmount);
    }
}
