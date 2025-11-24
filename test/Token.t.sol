// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import {Token} from "../contracts/src/examples/Token.sol";

contract TokenTest is Test {
     event Transfer(address indexed from, address indexed to, uint256 value);

    Token internal tok;
    address admin   = address(0xA11CE);
    address minter  = address(0xBEEF);
    address user1   = address(0x1111);
    address user2   = address(0x2222);

    bytes32 constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    function setUp() public {
        tok = new Token(admin);
        // grant extra roles for testing
        vm.prank(admin);
        tok.grantRole(MINTER_ROLE, minter);
        vm.prank(admin);
        tok.grantRole(PAUSER_ROLE, admin);
    }

    function testInitialSupplyToAdmin() public view {
    assertEq(tok.balanceOf(admin), 1_000_000e18);
    }


    function testMintByMinter() public {
        vm.prank(minter);
        tok.mint(user1, 5e18);
        assertEq(tok.balanceOf(user1), 5e18);
    }

    function testMintByNonMinterReverts() public {
        vm.expectRevert(); // AccessControl revert
        tok.mint(user1, 1e18);
    }

    function testPauseBlocksTransfer() public {
        // move some tokens to user1
        vm.prank(admin);
        tok.transfer(user1, 10e18);

        // pause
        vm.prank(admin);
        tok.pause();

        vm.prank(user1);
        vm.expectRevert(); // ERC20Pausable: token transfer while paused
        tok.transfer(user2, 1e18);
    }

    function testUnpauseAllowsTransfer() public {
        vm.startPrank(admin);
        tok.transfer(user1, 10e18);
        tok.pause();
        tok.unpause();
        vm.stopPrank();

        vm.prank(user1);
        tok.transfer(user2, 1e18);
        assertEq(tok.balanceOf(user2), 1e18);
    }

      function testEventsOnMint() public {
        vm.prank(minter);
        vm.expectEmit(true, true, false, true);
        emit Transfer(address(0), user1, 3e18);
        tok.mint(user1, 3e18);
    }

    function testBurnReducesSupplyAndBalance() public {
        // give user1 some
        vm.prank(admin);
        tok.transfer(user1, 5e18);

        // minter burns from user1
        vm.startPrank(minter);
        tok.burnFrom(user1, 2e18);
        vm.stopPrank();

        assertEq(tok.balanceOf(user1), 3e18);
        assertEq(tok.totalSupply(), 1_000_000e18 - 2e18);
    }

    

    function testNonPauserCannotPause() public {
    vm.prank(user1);
    vm.expectRevert(); // AccessControl: account ... is missing role PAUSER_ROLE
    tok.pause();
    }


}
