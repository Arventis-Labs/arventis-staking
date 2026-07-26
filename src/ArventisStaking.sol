// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title ArventisStaking
 * @notice Production-grade staking protocol with time-locks, dynamic rewards, and emergency safety controls.
 * @dev Secure by Practice - Fully auditable and heavily gas-optimized.
 */
contract ArventisStaking is ReentrancyGuard, Pausable, Ownable {
    using SafeERC20 for IERC20;

    /// @notice Represents a user's stake details packed into a single 32-byte storage slot.
    struct StakeInfo {
        uint128 amount; // 16 bytes | Staked amount (up to ~3.4e38 wei)
        uint32 timestamp; // 4 bytes  | Stake creation timestamp (valid until year 2106)
        uint32 lastClaimTimestamp; // 4 bytes  | Last reward claim timestamp
        uint32 lockDuration; // 4 bytes  | Lockup duration in seconds
        uint16 multiplier; // 2 bytes  | Reward multiplier (e.g., 100 = 1.0x, 150 = 1.5x)
        bool isActive; // 1 byte   | Active stake status flag
    } // Total = 31 bytes (Fits tightly in 1 slot)

    // --- Custom Errors ---
    error AmountMustBeGreaterThanZero();
    error InvalidLockDuration();
    error StakeNotFound();
    error StakeStillLocked();

    // --- State Variables ---
    IERC20 public immutable stakingToken;
    IERC20 public immutable rewardToken;
    uint256 public rewardRatePerSecond;

    mapping(address => StakeInfo[]) public userStakes;

    // --- Events ---
    event Staked(
        address indexed user, uint256 indexed stakeIndex, uint256 amount, uint256 lockDuration, uint256 multiplier
    );
    event Withdrawn(address indexed user, uint256 indexed stakeIndex, uint256 amount);
    event RewardsClaimed(address indexed user, uint256 amount);
    event RewardRateUpdated(uint256 oldRate, uint256 newRate);

    constructor(address _stakingToken, address _rewardToken) Ownable(msg.sender) {
        stakingToken = IERC20(_stakingToken);
        rewardToken = IERC20(_rewardToken);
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

    // --- Staking Logic ---

    function stake(uint256 _amount, uint256 _lockDuration) external nonReentrant whenNotPaused {
        if (_amount == 0) revert AmountMustBeGreaterThanZero();

        uint16 multiplier = 100;

        if (_lockDuration == 30 days) {
            multiplier = 120;
        } else if (_lockDuration == 90 days) {
            multiplier = 150;
        } else if (_lockDuration != 0) {
            revert InvalidLockDuration();
        }

        stakingToken.safeTransferFrom(msg.sender, address(this), _amount);

        userStakes[msg.sender].push(
            StakeInfo({
                amount: uint128(_amount),
                timestamp: uint32(block.timestamp),
                lastClaimTimestamp: uint32(block.timestamp),
                lockDuration: uint32(_lockDuration),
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
        uint256 duration = block.timestamp - currentStake.lastClaimTimestamp;
        uint256 baseReward = (uint256(currentStake.amount) * duration * rewardRatePerSecond) / 1e18;
        return (baseReward * currentStake.multiplier) / 100;
    }

    function claimRewards() external nonReentrant whenNotPaused {
        uint256 totalReward = 0;
        uint256 stakeCount = userStakes[msg.sender].length;

        for (uint256 i = 0; i < stakeCount; i++) {
            if (userStakes[msg.sender][i].isActive) {
                uint256 reward = calculateReward(msg.sender, i);
                if (reward > 0) {
                    totalReward += reward;
                    userStakes[msg.sender][i].lastClaimTimestamp = uint32(block.timestamp);
                }
            }
        }

        if (totalReward == 0) revert AmountMustBeGreaterThanZero();
        rewardToken.safeTransfer(msg.sender, totalReward);

        emit RewardsClaimed(msg.sender, totalReward);
    }

    function withdraw(uint256 _index) external nonReentrant whenNotPaused {
        if (_index >= userStakes[msg.sender].length) revert StakeNotFound();
        StakeInfo storage currentStake = userStakes[msg.sender][_index];

        if (!currentStake.isActive) revert StakeNotFound();
        if (block.timestamp < currentStake.timestamp + currentStake.lockDuration) revert StakeStillLocked();

        uint256 pendingReward = calculateReward(msg.sender, _index);

        uint256 amountToTransfer = currentStake.amount;
        currentStake.isActive = false;
        currentStake.amount = 0;

        stakingToken.safeTransfer(msg.sender, amountToTransfer);

        if (pendingReward > 0) {
            rewardToken.safeTransfer(msg.sender, pendingReward);
            emit RewardsClaimed(msg.sender, pendingReward);
        }

        emit Withdrawn(msg.sender, _index, amountToTransfer);
    }
}
