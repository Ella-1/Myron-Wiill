// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@chainlink/contracts/src/v0.8/automation/interfaces/AutomationCompatibleInterface.sol";

contract MyronWill20 is AutomationCompatibleInterface {
    struct Will {
        uint256 lastCheckIn;
        uint256 inactivityPeriod;
        address owner;
        address payable[] beneficiaries;
        mapping(address => uint256) allocations;
        uint256 balance;
        bool active;
    }

    mapping(address => mapping(uint256 => Will)) public wills; // Allows multiple wills per user
    mapping(address => uint256) public willCount; // Tracks number of wills per user
    mapping(address => bool) public registeredUsers; // Tracks if a user has registered
    address[] public allUsers; // Stores all registered users

    address public feeReceiver;
    uint256 public constant FEE_PERCENTAGE = 110; // 1.1% (scaled by 10000)

    event CheckIn(address indexed owner, uint256 willId, uint256 timestamp);
    event FundsDistributed(
        address indexed owner,
        uint256 willId,
        address indexed beneficiary,
        uint256 amount
    );
    event BeneficiariesUpdated(address indexed owner, uint256 willId);
    event Withdrawn(address indexed owner, uint256 willId, uint256 amount);
    event Registered(
        address indexed owner,
        uint256 willId,
        uint256 inactivityPeriod
    );
    event FeeReceiverUpdated(address indexed newFeeReceiver);
    event Deposited(address indexed owner, uint256 willId, uint256 amount);
    event WillDeactivated(address indexed owner, uint256 indexed willId);
    event WillActivated(address indexed owner, uint256 indexed willId);

    modifier onlyWillOwner(uint256 willId) {
        require(
            wills[msg.sender][willId].owner == msg.sender,
            "Not the owner of this will"
        );
        _;
    }

    modifier onlyAdmin() {
        require(msg.sender == feeReceiver, "Not the admin");
        _;
    }

    constructor(address _feeReceiver) {
        feeReceiver = _feeReceiver;
    }

    function register(uint256 _inactivityPeriod) external {
        uint256 willId = willCount[msg.sender] + 1;
        willCount[msg.sender] = willId;
        wills[msg.sender][willId].owner = msg.sender;
        wills[msg.sender][willId].inactivityPeriod = _inactivityPeriod;
        wills[msg.sender][willId].lastCheckIn = block.timestamp;
        wills[msg.sender][willId].active = true;

        // Track registered users
        if (!registeredUsers[msg.sender]) {
            registeredUsers[msg.sender] = true;
            allUsers.push(msg.sender); // Store all users for iteration
        }

        emit Registered(msg.sender, willId, _inactivityPeriod);
    }

    function checkIn(uint256 willId) external onlyWillOwner(willId) {
        wills[msg.sender][willId].lastCheckIn = block.timestamp;
        emit CheckIn(msg.sender, willId, block.timestamp);
    }

    function updateBeneficiaries(
        uint256 willId,
        address payable[] calldata _beneficiaries,
        uint256[] calldata _allocations
    ) external onlyWillOwner(willId) {
        require(
            _beneficiaries.length == _allocations.length,
            "Mismatched input lengths"
        );
        uint256 totalAllocation;

        delete wills[msg.sender][willId].beneficiaries;
        for (uint256 i = 0; i < _beneficiaries.length; i++) {
            wills[msg.sender][willId].beneficiaries.push(_beneficiaries[i]);
            wills[msg.sender][willId].allocations[
                _beneficiaries[i]
            ] = _allocations[i];
            totalAllocation += _allocations[i];
        }
        require(totalAllocation == 100, "Total allocation must be 100%");
        emit BeneficiariesUpdated(msg.sender, willId);
    }

    function executeTransfer(address userAddress, uint256 willId) public {
        Will storage userWill = wills[userAddress][willId];
        require(userWill.active, "Will is not active");
        uint256 contractBalance = userWill.balance;
        require(contractBalance > 0, "No funds to distribute");

        // Calculate and transfer fee (1.1%)
        uint256 fee = (contractBalance * FEE_PERCENTAGE) / 10000;
        require(fee > 0, "Fee amount too small"); // Ensure fee is meaningful

        // Safe transfer to fee receiver
        (bool feeSuccess, ) = payable(feeReceiver).call{value: fee}("");
        require(feeSuccess, "Fee transfer failed");

        uint256 remainingBalance = contractBalance - fee;

        // Distribute to beneficiaries
        for (uint256 i = 0; i < userWill.beneficiaries.length; i++) {
            address payable beneficiary = userWill.beneficiaries[i];
            uint256 amount = (remainingBalance *
                userWill.allocations[beneficiary]) / 100;
            if (amount > 0) {
                (bool success, ) = beneficiary.call{value: amount}("");
                require(success, "Transfer failed");
                emit FundsDistributed(
                    userWill.owner,
                    willId,
                    beneficiary,
                    amount
                );
            }
        }

        userWill.balance = 0;
        userWill.active = false;
    }

    function depositFunds(
        uint256 willId
    ) external payable onlyWillOwner(willId) {
        require(msg.value > 0, "Must send some ETH");
        Will storage userWill = wills[msg.sender][willId];

        userWill.balance += msg.value;

        // Automatically activate the will if it was inactive
        if (!userWill.active) {
            userWill.active = true;
            emit WillActivated(msg.sender, willId);
        }

        emit Deposited(msg.sender, willId, msg.value);
    }

    function withdraw(uint256 willId) external onlyWillOwner(willId) {
        Will storage userWill = wills[msg.sender][willId];
        uint256 contractBalance = userWill.balance;
        require(contractBalance > 0, "No funds to withdraw");

        payable(msg.sender).transfer(contractBalance);
        userWill.balance = 0;

        // Deactivate the will when balance reaches zero
        userWill.active = false;
        emit WillDeactivated(msg.sender, willId);

        emit Withdrawn(msg.sender, willId, contractBalance);
    }

    function deactivateWill(uint256 willId) external onlyWillOwner(willId) {
        Will storage userWill = wills[msg.sender][willId];
        require(userWill.active, "Will is already inactive");
        userWill.active = false;
        emit WillDeactivated(msg.sender, willId);
    }

    function activateWill(uint256 willId) external onlyWillOwner(willId) {
        Will storage userWill = wills[msg.sender][willId];
        require(!userWill.active, "Will is already active"); // ✅ Corrected
        userWill.active = true;
        emit WillActivated(msg.sender, willId);
    }

    function getAllUsers() public view returns (address[] memory) {
        return allUsers; // This works if allUsers is an array
    }

    function updateFeeReceiver(address newFeeReceiver) external onlyAdmin {
        feeReceiver = newFeeReceiver;
        emit FeeReceiverUpdated(newFeeReceiver);
    }

    function checkUpkeep(
        bytes calldata
    )
        external
        view
        override
        returns (bool upkeepNeeded, bytes memory performData)
    {
        address[] memory expiredUsers = new address[](allUsers.length);
        uint256[] memory expiredWillIds = new uint256[](allUsers.length);
        uint256 count = 0;

        for (uint256 i = 0; i < allUsers.length; i++) {
            address user = allUsers[i];
            for (uint256 j = 1; j <= willCount[user]; j++) {
                if (
                    block.timestamp >
                    wills[user][j].lastCheckIn +
                        wills[user][j].inactivityPeriod &&
                    wills[user][j].balance > 0
                ) {
                    expiredUsers[count] = user;
                    expiredWillIds[count] = j;
                    count++;
                }
            }
        }

        if (count > 0) {
            // ✅ Keep only this occurrence
            address[] memory finalExpiredUsers = new address[](count);
            uint256[] memory finalExpiredWillIds = new uint256[](count);
            for (uint256 i = 0; i < count; i++) {
                finalExpiredUsers[i] = expiredUsers[i];
                finalExpiredWillIds[i] = expiredWillIds[i];
            }
            upkeepNeeded = true;
            performData = abi.encode(finalExpiredUsers, finalExpiredWillIds);
        } else {
            upkeepNeeded = false;
            performData = "";
        }
    }

    function performUpkeep(bytes calldata performData) external override {
        (address[] memory expiredUsers, uint256[] memory expiredWillIds) = abi
            .decode(performData, (address[], uint256[]));
        for (uint256 i = 0; i < expiredUsers.length; i++) {
            executeTransfer(expiredUsers[i], expiredWillIds[i]);
        }
    }

    receive() external payable {
        uint256 willId = willCount[msg.sender];
        wills[msg.sender][willId].balance += msg.value;
    }
}
