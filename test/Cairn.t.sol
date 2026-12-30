// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {CairnVault} from "../src/CairnVault.sol";

contract CairnTest is Test {
    address constant USDC = 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913;
    address owner = makeAddr("owner");
    address alice = makeAddr("alice");

    function setUp() public {
        vm.createSelectFork("https://mainnet.base.org");
        CairnVault impl = new CairnVault();
        bytes memory init = abi.encodeWithSelector(CairnVault.initialize.selector, USDC, owner);
        vault = CairnVault(address(new ERC1967Proxy(address(impl), init)));
        deal(USDC, alice, 1000e6);
    }

    function test_DepositWithdrawAndPoints() public {
        vm.startPrank(alice);
        IERC20(USDC).approve(address(vault), 100e6);
        vault.deposit(100e6, alice);
        assertEq(vault.balanceOf(alice), 100e6);
        assertGt(vault.totalAssets(), 0);
        vm.warp(block.timestamp + 1 days);
        assertGt(vault.getPoints(alice), 0);
        vault.redeem(100e6, alice, alice);
        vm.stopPrank();
    }

    CairnVault vault;
}
