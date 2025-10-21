// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC1155} from "openzeppelin/token/ERC1155/ERC1155.sol";
import {Ownable} from "openzeppelin/access/Ownable.sol";
import {Pausable} from "openzeppelin/security/Pausable.sol";
import {ObservationLog} from "./ObservationLog.sol";

contract Species1155 is ERC1155, Ownable, Pausable {
    event CollectibleMinted(
        uint256 indexed speciesId,
        address indexed observer,
        address indexed recipient,
        uint256 serial,
        bytes32 obsId
    );

    ObservationLog public immutable LOG;

    mapping(uint256 => string) public uriBySpecies;
    mapping(uint256 => uint256) public nextSerial;

    constructor(string memory defaultURI, ObservationLog _log, address owner_)
        ERC1155(defaultURI)
    {
        LOG = _log;
        _transferOwnership(owner_);
    }

    function setURI(uint256 speciesId, string calldata uri_) external onlyOwner {
        uriBySpecies[speciesId] = uri_;
        emit URI(uri_, speciesId);
    }

    function uri(uint256 id) public view override returns (string memory) {
        string memory u = uriBySpecies[id];
        return bytes(u).length == 0 ? super.uri(id) : u;
    }

    function pause() external onlyOwner { _pause(); }
    function unpause() external onlyOwner { _unpause(); }

    function mintWithAllowance(
        uint256 speciesId,
        uint32 amount,
        address recipient,
        bytes32 obsId
    ) external whenNotPaused {
        require(recipient != address(0), "ZERO_RECIPIENT");
        LOG.consumeMintAllowance(msg.sender, speciesId, amount);

        _mint(recipient, speciesId, amount, "");
        uint256 start = nextSerial[speciesId];
        unchecked { nextSerial[speciesId] = start + amount; }

        for (uint32 i = 0; i < amount; i++) {
            emit CollectibleMinted(speciesId, msg.sender, recipient, start + i, obsId);
        }
    }
}
