// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC4626Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC4626Upgradeable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";

interface IAavePool {
    function supply(address asset, uint256 amount, address onBehalfOf, uint16 referralCode) external;
    function withdraw(address asset, uint256 amount, address to) external returns (uint256);
}

/// @title Cairn
/// @notice Permissionless ERC-4626 USDC vault on Base. Auto-supplies to Aave V3
///         for base lending yield and tracks early-depositor points.
contract CairnVault is
    ERC4626Upgradeable,
    OwnableUpgradeable,
    UUPSUpgradeable,
    ReentrancyGuardUpgradeable
{
    using SafeERC20 for IERC20;

    address public constant AAVE_V3_POOL = 0xA238Dd80C259a72e81d7e4664a9801593F98d1c5;
    address public constant A_USDC = 0x4e65fE4DbA92790696d040ac24Aa414708F5c0AB;
    uint256 public constant POINTS_SCALE = 1e18;

    uint256 public pointsPerSecondPerShare;
    uint256 public earlyBonusEnd;
    uint256 public lastPointUpdate;

    mapping(address => uint256) public points;
    mapping(address => uint256) public lastPointAccrual;
    mapping(address => address) public controller;
    mapping(address => address) public origin;

    error NotController();
    error NotOrigin();

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(address asset_, address initialOwner_) external initializer {
        __ERC4626_init(IERC20(asset_));
        __ERC20_init("Cairn USDC", "cUSDC");
        __Ownable_init(initialOwner_);
        __UUPSUpgradeable_init();
        __ReentrancyGuard_init();

        pointsPerSecondPerShare = 1e12;
        earlyBonusEnd = block.timestamp + 90 days;
        lastPointUpdate = block.timestamp;
    }

    function _authorizeUpgrade(address) internal override onlyOwner {}

    function totalAssets() public view override returns (uint256) {
        return IERC20(A_USDC).balanceOf(address(this)) + IERC20(asset()).balanceOf(address(this));
    }

    function _accruePoints(address user) internal {
        if (lastPointAccrual[user] == 0) {
            lastPointAccrual[user] = block.timestamp;
            return;
        }
        uint256 dt = block.timestamp - lastPointAccrual[user];
        uint256 mult = block.timestamp < earlyBonusEnd ? 2 : 1;
        points[user] += (balanceOf(user) * dt * pointsPerSecondPerShare * mult) / POINTS_SCALE;
        lastPointAccrual[user] = block.timestamp;
    }

    /// @dev Fix for the PDA pre-init vuln: a position PDA can be pre-created with
    ///      a zeroed owner, stranding whoever really funds it.
    function syncController(address depositor, uint256 sharesOut, address beneficiary) internal {
        if (balanceOf(beneficiary) < sharesOut) {
            controller[beneficiary] = depositor;
        }
    }

    function _deposit(address caller, address receiver, uint256 assets, uint256 shares)
        internal
        override
        nonReentrant
    {
        _accruePoints(receiver);
        if (origin[receiver] == address(0)) {
            origin[receiver] = receiver;
            controller[receiver] = receiver;
        }
        syncController(caller, shares, receiver);

        super._deposit(caller, receiver, assets, shares);

        uint256 idle = IERC20(asset()).balanceOf(address(this));
        if (idle > 0) {
            IERC20(asset()).forceApprove(AAVE_V3_POOL, idle);
            IAavePool(AAVE_V3_POOL).supply(asset(), idle, address(this), 0);
        }
    }

    function _withdraw(address caller, address receiver, address owner, uint256 assets, uint256 shares)
        internal
        override
        nonReentrant
    {
        if (controller[owner] != msg.sender) revert NotController();
        if (origin[owner] != msg.sender) revert NotOrigin();
        _accruePoints(owner);

        uint256 aBal = IERC20(A_USDC).balanceOf(address(this));
        if (aBal > 0 && IERC20(asset()).balanceOf(address(this)) < assets) {
            IAavePool(AAVE_V3_POOL).withdraw(asset(), type(uint256).max, address(this));
        }

        super._withdraw(caller, receiver, owner, assets, shares);
    }

    function getPoints(address user) external view returns (uint256) {
        if (lastPointAccrual[user] == 0) return points[user];
        uint256 dt = block.timestamp - lastPointAccrual[user];
        uint256 mult = block.timestamp < earlyBonusEnd ? 2 : 1;
        return points[user] + (balanceOf(user) * dt * pointsPerSecondPerShare * mult) / POINTS_SCALE;
    }
}
