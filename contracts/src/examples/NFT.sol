// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC721} from "openzeppelin/token/ERC721/ERC721.sol";
import {AccessControl} from "openzeppelin/access/AccessControl.sol";

contract NFT is ERC721, AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    uint256 public nextId;

    constructor(address admin) ERC721("DemoNFT", "DNFT") {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(MINTER_ROLE, admin);
    }

    function safeMint(address to) external onlyRole(MINTER_ROLE) {
        _safeMint(to, ++nextId);
    }

    // Required because both ERC721 and AccessControl implement supportsInterface
    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(AccessControl, ERC721)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
