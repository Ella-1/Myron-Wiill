// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract MyronWill7 {
    struct Will {
        address owner;
        mapping(address => uint256) beneficiaries; // Address => Percentage (e.g., 50 for 50%)
        address[] beneficiaryAddresses;
        uint256 lastActivity;
        uint256 inactivityThreshold; // No default value here
        bool isActive;
        uint256 willAmount; // Amount allocated for the will
    }

    mapping(address => Will) public wills;
    address public treasuryWallet; // Configurable treasury wallet
    uint256 public feePercentage = 110; // 1.1% (110 basis points)
    address public admin; // Admin address to update treasury wallet
    bool public paused; // Emergency stop

    event FundsDistributed(address indexed owner, address indexed beneficiary, uint256 amount);
    event FundsDeposited(address indexed owner, uint256 amount);
    event BeneficiaryAdded(address indexed owner, address indexed beneficiary, uint256 percentage);
    event FeeCollected(address indexed user, uint256 feeAmount);
    event TreasuryWalletUpdated(address indexed newTreasuryWallet);
    event FeePercentageUpdated(uint256 newFeePercentage);
    event AdminUpdated(address indexed newAdmin);
    event Paused(bool paused);

    constructor(address _treasuryWallet) {
        treasuryWallet = _treasuryWallet;
        admin = msg.sender; // Set deployer as admin
    }

    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin can call this function");
        _;
    }

    modifier onlyOwner(address _owner) {
        require(msg.sender == _owner, "Only the owner can call this function");
        _;
    }

    modifier whenNotPaused() {
        require(!paused, "Contract is paused");
        _;
    }

    function updateTreasuryWallet(address _newTreasuryWallet) external onlyAdmin {
        require(_newTreasuryWallet != address(0), "Invalid address");
        treasuryWallet = _newTreasuryWallet;
        emit TreasuryWalletUpdated(_newTreasuryWallet);
    }

    function updateFeePercentage(uint256 _newFeePercentage) external onlyAdmin {
        require(_newFeePercentage <= 1000, "Fee percentage too high"); // Max 10%
        feePercentage = _newFeePercentage;
        emit FeePercentageUpdated(_newFeePercentage);
    }

    function transferAdmin(address _newAdmin) external onlyAdmin {
        require(_newAdmin != address(0), "Invalid address");
        admin = _newAdmin;
        emit AdminUpdated(_newAdmin);
    }

    function setPaused(bool _paused) external onlyAdmin {
        paused = _paused;
        emit Paused(_paused);
    }

    function depositFunds(uint256 _inactivityThreshold) external payable whenNotPaused {
        require(wills[msg.sender].owner == address(0), "Will already exists");
        require(msg.value > 0, "Must send some ETH to deposit funds");

        // Calculate fee (1.1% of the deposited amount)
        uint256 feeAmount = (msg.value * feePercentage) / 10000;
        uint256 remainingAmount = msg.value - feeAmount;

        // Send fee to treasury wallet
        payable(treasuryWallet).transfer(feeAmount);
        emit FeeCollected(msg.sender, feeAmount);

        // Initialize will
        wills[msg.sender].owner = msg.sender;
        wills[msg.sender].inactivityThreshold = _inactivityThreshold;
        wills[msg.sender].lastActivity = block.timestamp;
        wills[msg.sender].isActive = true;
        wills[msg.sender].willAmount = remainingAmount; // Store the will amount

        // Emit event for the remaining amount deposited
        emit FundsDeposited(msg.sender, remainingAmount);
    }

    function addBeneficiary(address _beneficiary, uint256 _percentage) external onlyOwner(msg.sender) whenNotPaused {
        require(_percentage > 0 && _percentage <= 100, "Invalid percentage");
        wills[msg.sender].beneficiaries[_beneficiary] = _percentage;
        wills[msg.sender].beneficiaryAddresses.push(_beneficiary);
        emit BeneficiaryAdded(msg.sender, _beneficiary, _percentage);
    }

    function updateActivity() external onlyOwner(msg.sender) whenNotPaused {
        wills[msg.sender].lastActivity = block.timestamp;
    }

    function checkAndDistributeFunds() external whenNotPaused {
        Will storage will = wills[msg.sender];
        require(will.isActive, "Will is not active");

        // Check if inactivity threshold has been met
        require(block.timestamp >= will.lastActivity + will.inactivityThreshold, "Inactivity threshold not met");

        uint256 totalBalance = will.willAmount; // Use the will amount for distribution
        require(totalBalance > 0, "No funds to distribute");

        // Deduct treasury fee from the total balance
        uint256 feeAmount = (totalBalance * feePercentage) / 10000;
        uint256 remainingAmount = totalBalance - feeAmount;
        payable(treasuryWallet).transfer(feeAmount);
        emit FeeCollected(msg.sender, feeAmount);

        // Distribute funds to beneficiaries
        for (uint256 i = 0; i < will.beneficiaryAddresses.length; i++) {
            address beneficiary = will.beneficiaryAddresses[i];
            uint256 percentage = will.beneficiaries[beneficiary];
            uint256 amount = (remainingAmount * percentage) / 100;
            payable(beneficiary).transfer(amount);
            emit FundsDistributed(msg.sender, beneficiary, amount);
        }

        // Deactivate the will after distribution
        will.isActive = false;
    }

    function activateWill() external onlyOwner(msg.sender) whenNotPaused {
        wills[msg.sender].isActive = true;
    }

    function deactivateWill() external onlyOwner(msg.sender) whenNotPaused {
        wills[msg.sender].isActive = false;
    }
}