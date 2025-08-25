// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract MyronWill10 {
    struct Will {
        uint256 id; // Unique ID for the will
        address owner;
        mapping(address => uint256) beneficiaries; // Address => Percentage (e.g., 50 for 50%)
        address[] beneficiaryAddresses;
        uint256 lastActivity;
        uint256 inactivityThreshold; // No default value here
        bool isActive;
        uint256 willAmount; // Amount allocated for the will
    }

    mapping(address => Will[]) public wills; // Array of wills per user
    address public treasuryWallet; // Configurable treasury wallet
    uint256 public feePercentage = 110; // 1.1% (110 basis points)
    address public admin; // Admin address to update treasury wallet
    bool public paused; // Emergency stop
    uint256 public nextWillId; // Counter for unique will IDs
    bool public testMode; // Test mode flag

    event FundsDistributed(address indexed owner, uint256 indexed willId, address indexed beneficiary, uint256 amount);
    event FundsDeposited(address indexed owner, uint256 indexed willId, uint256 amount);
    event BeneficiaryAdded(address indexed owner, uint256 indexed willId, address indexed beneficiary, uint256 percentage);
    event FeeCollected(address indexed user, uint256 feeAmount);
    event TreasuryWalletUpdated(address indexed newTreasuryWallet);
    event FeePercentageUpdated(uint256 newFeePercentage);
    event AdminUpdated(address indexed newAdmin);
    event Paused(bool paused);
    event FundsWithdrawn(address indexed owner, uint256 indexed willId, uint256 amount);
    event WillCreated(address indexed owner, uint256 indexed willId);
    event TestModeToggled(bool testMode);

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

    function toggleTestMode(bool _testMode) external onlyAdmin {
        testMode = _testMode;
        emit TestModeToggled(_testMode);
    }

    function depositFunds(uint256 _inactivityThreshold) external payable whenNotPaused {
        require(msg.value > 0, "Must send some ETH to deposit funds");

        // Calculate fee (1.1% of the deposited amount)
        uint256 feeAmount = (msg.value * feePercentage) / 10000;
        uint256 remainingAmount = msg.value - feeAmount;

        // Send fee to treasury wallet
        payable(treasuryWallet).transfer(feeAmount);
        emit FeeCollected(msg.sender, feeAmount);

        // Create a new will
        Will storage newWill = wills[msg.sender].push();
        newWill.id = nextWillId++;
        newWill.owner = msg.sender;
        newWill.inactivityThreshold = testMode ? 10 : _inactivityThreshold; // Use 10 seconds in test mode
        newWill.lastActivity = block.timestamp;
        newWill.isActive = true;
        newWill.willAmount = remainingAmount;

        // Emit events
        emit WillCreated(msg.sender, newWill.id);
        emit FundsDeposited(msg.sender, newWill.id, remainingAmount);
    }

    function addBeneficiary(uint256 _willId, address _beneficiary, uint256 _percentage) external onlyOwner(msg.sender) whenNotPaused {
        require(_percentage > 0 && _percentage <= 100, "Invalid percentage");
        Will storage will = wills[msg.sender][_willId];
        will.beneficiaries[_beneficiary] = _percentage;
        will.beneficiaryAddresses.push(_beneficiary);
        emit BeneficiaryAdded(msg.sender, _willId, _beneficiary, _percentage);
    }

    function updateActivity(uint256 _willId) external onlyOwner(msg.sender) whenNotPaused {
        Will storage will = wills[msg.sender][_willId];
        will.lastActivity = block.timestamp;
    }

    function checkAndDistributeFunds(uint256 _willId) external whenNotPaused {
        Will storage will = wills[msg.sender][_willId];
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
            emit FundsDistributed(msg.sender, _willId, beneficiary, amount);
        }

        // Deactivate the will after distribution
        will.isActive = false;
    }

    function activateWill(uint256 _willId) external onlyOwner(msg.sender) whenNotPaused {
        Will storage will = wills[msg.sender][_willId];
        will.isActive = true;
    }

    function deactivateWill(uint256 _willId) external onlyOwner(msg.sender) whenNotPaused {
        Will storage will = wills[msg.sender][_willId];
        will.isActive = false;
    }

    // Function to check the balance of ETH deposited by a user for a specific will
    function getWillBalance(uint256 _willId) external view returns (uint256) {
        return wills[msg.sender][_willId].willAmount;
    }

    // Function to withdraw funds (only if the will is not active)
    function withdrawFunds(uint256 _willId) external onlyOwner(msg.sender) whenNotPaused {
        Will storage will = wills[msg.sender][_willId];
        require(!will.isActive, "Cannot withdraw funds while the will is active");

        uint256 amount = will.willAmount;
        require(amount > 0, "No funds to withdraw");

        // Reset the will amount
        will.willAmount = 0;

        // Transfer funds back to the owner
        payable(msg.sender).transfer(amount);
        emit FundsWithdrawn(msg.sender, _willId, amount);
    }

    // Function to get the number of wills for a user
    function getNumberOfWills(address _owner) external view returns (uint256) {
        return wills[_owner].length;
    }
}