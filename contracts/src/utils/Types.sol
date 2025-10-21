// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

library Types {
    // 6-byte geohash prefix (ASCII chars, left-aligned)
    type Geo6 is bytes6;

    struct VerifiedObservation {
        bytes32 obsId;
        uint256 speciesId;
        uint64  time;
        bytes6  geohashPrec;
        bytes32 mediaHash;
        uint16  modelVersion;
        address verifier;
        address observer;
    }
}
