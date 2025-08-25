// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract MyronWill3 {
    struct Will {
        address owner;
        mapping(address => uint256) beneficiaries;
        address[] beneficiaryAddresses;
        uint256 lastActivity;
        uint256 inactivityThreshold;
        bool isActive;
    }

    mapping(address => Will) public wills;

    event FundsDistributed(address indexed owner, address indexed beneficiary, uint256 amount);

    constructor() {}

    modifier onlyOwner(address _owner) {
        require(msg.sender == _owner, "Only the owner can call this function");
        _;
    }

    function createWill(uint256 _inactivityThreshold) external {
        require(wills[msg.sender].owner == address(0), "Will already exists");
        wills[msg.sender].owner = msg.sender;
        wills[msg.sender].inactivityThreshold = _inactivityThreshold;
        wills[msg.sender].isActive = false;
    }

    function addBeneficiary(address _beneficiary, uint256 _percentage) external onlyOwner(msg.sender) {
        require(_percentage > 0 && _percentage <= 100, "Invalid percentage");
        wills[msg.sender].beneficiaries[_beneficiary] = _percentage;
        wills[msg.sender].beneficiaryAddresses.push(_beneficiary);
    }

    function updateActivity() external onlyOwner(msg.sender) {
        wills[msg.sender].lastActivity = block.timestamp;
    }

    function distributeFunds() external onlyOwner(msg.sender) {
        Will storage will = wills[msg.sender];
        require(block.timestamp >= will.lastActivity + will.inactivityThreshold, "Inactivity threshold not met");
        require(will.isActive, "Will is not active");

        uint256 totalBalance = address(this).balance;
        require(totalBalance > 0, "No funds to distribute");

        for (uint256 i = 0; i < will.beneficiaryAddresses.length; i++) {
            address beneficiary = will.beneficiaryAddresses[i];
            uint256 percentage = will.beneficiaries[beneficiary];
            uint256 amount = (totalBalance * percentage) / 100;
            payable(beneficiary).transfer(amount);
            emit FundsDistributed(msg.sender, beneficiary, amount);
        }
    }

    function activateWill() external onlyOwner(msg.sender) {
        wills[msg.sender].isActive = true;
    }

    function deactivateWill() external onlyOwner(msg.sender) {
        wills[msg.sender].isActive = false;
    }

    receive() external payable {}
}