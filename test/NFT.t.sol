// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import {NFT} from "../contracts/src/examples/NFT.sol";

contract NFTTest is Test {
    NFT internal nft;
    address admin   = address(0xA11CE);
    address minter  = address(0xBEEF);
    address user1   = address(0x1111);

    bytes32 constant MINTER_ROLE = keccak256("MINTER_ROLE");

    function setUp() public {
        nft = new NFT(admin);
        vm.prank(admin);
        nft.grantRole(MINTER_ROLE, minter);
    }

    function testSupportsInterface() public view {
        // ERC165
        assertTrue(nft.supportsInterface(0x01ffc9a7));
        // ERC721
        assertTrue(nft.supportsInterface(0x80ac58cd));
    }

    function testSafeMintIncrementsIdAndOwnership() public {
        vm.prank(minter);
        nft.safeMint(user1);
        assertEq(nft.ownerOf(1), user1);

        vm.prank(minter);
        nft.safeMint(user1);
        assertEq(nft.ownerOf(2), user1);
    }

    function testNonMinterReverts() public {
        vm.expectRevert(); // AccessControl revert
        nft.safeMint(user1);
    }
}
