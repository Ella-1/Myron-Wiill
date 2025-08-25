// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract MyronWill2 {
    address public owner;
    mapping(address => uint256) public beneficiaries;
    uint256 public lastActivity;
    uint256 public inactivityThreshold;
    address[] public beneficiaryAddresses;
    bool public isWillActive; // Add this state variable

    event FundsDistributed(address indexed beneficiary, uint256 amount);

    constructor() {
        owner = msg.sender;
        inactivityThreshold = 10; // 10 seconds for testing
        isWillActive = false; // Initialize as inactive
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "Only the owner can call this function");
        _;
    }

    function addBeneficiary(address _beneficiary, uint256 _percentage) external onlyOwner {
        require(_percentage > 0 && _percentage <= 100, "Invalid percentage");
        beneficiaries[_beneficiary] = _percentage;
        beneficiaryAddresses.push(_beneficiary);
    }

    function updateActivity() external onlyOwner {
        lastActivity = block.timestamp;
    }

    function distributeFunds() external {
        require(block.timestamp >= lastActivity + inactivityThreshold, "Inactivity threshold not met");
        require(isWillActive, "Will is not active"); // Ensure will is active

        uint256 totalBalance = address(this).balance;
        require(totalBalance > 0, "No funds to distribute");

        for (uint256 i = 0; i < beneficiaryAddresses.length; i++) {
            address beneficiary = beneficiaryAddresses[i];
            uint256 percentage = beneficiaries[beneficiary];
            uint256 amount = (totalBalance * percentage) / 100;
            payable(beneficiary).transfer(amount);
            emit FundsDistributed(beneficiary, amount);
        }
    }

    function activateWill() external onlyOwner {
        isWillActive = true;
    }

    function deactivateWill() external onlyOwner {
        isWillActive = false;
    }

    receive() external payable {}
}