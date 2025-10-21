// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {AccessControl} from "openzeppelin/access/AccessControl.sol";

/// @title VerifierRegistry
/// @notice Manages roles for experts and quorum-finalizers.
contract VerifierRegistry is AccessControl {
    bytes32 public constant EXPERT_ROLE = keccak256("EXPERT_ROLE");
    bytes32 public constant QUORUM_ROLE = keccak256("QUORUM_ROLE");

    constructor(address admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
    }

    function isExpert(address a) external view returns (bool) {
        return hasRole(EXPERT_ROLE, a);
    }

    function isQuorum(address a) external view returns (bool) {
        return hasRole(QUORUM_ROLE, a);
    }
}
