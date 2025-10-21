// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

library Errors {
    error AlreadyVerified();
    error NotAuthorized();
    error ZeroAddress();
    error InvalidParams();
    error NotFound();
    error NotActive();
    error PrefixMismatch();
    error SpeciesMismatch();
    error TimeOutOfRange();
    error InsufficientFunds();
    error DoubleClaim();
    error FeeTooHigh();
    error NotVerifier();
    error Not1155();
    error ObsNotVerified();
    error ZeroObserver();
    error AllowanceLow();
    error ZeroRecipient();
}
