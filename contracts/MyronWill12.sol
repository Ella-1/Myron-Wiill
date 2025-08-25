// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@chainlink/contracts/src/v0.8/automation/interfaces/AutomationCompatibleInterface.sol";

contract MyronWill11 is AutomationCompatibleInterface {
    struct User {
        uint256 lastCheckIn;
        uint256 inactivityPeriod;
        address owner;
        address payable[] beneficiaries;
        mapping(address => uint256) allocations;
        uint256 balance;
    }

    mapping(address => User) public users;
    address public feeReceiver;
    uint256 public constant FEE_PERCENTAGE = 110; // 1.1% (scaled by 10000)
    event CheckIn(address indexed owner, uint256 timestamp);
    event FundsDistributed(
        address indexed owner,
        address indexed beneficiary,
        uint256 amount
    );
    event BeneficiariesUpdated(address indexed owner);
    event Withdrawn(address indexed owner, uint256 amount);
    event Registered(address indexed owner, uint256 inactivityPeriod);
    event FeeReceiverUpdated(address indexed newFeeReceiver);
    event Deposited(address indexed owner, uint256 amount); // New event

    modifier onlyOwner() {
        require(users[msg.sender].owner == msg.sender, "Not the owner");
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
        require(users[msg.sender].owner == address(0), "Already registered");
        users[msg.sender].owner = msg.sender;
        users[msg.sender].inactivityPeriod = _inactivityPeriod;
        users[msg.sender].lastCheckIn = block.timestamp;
        emit Registered(msg.sender, _inactivityPeriod);
    }

    function checkIn() external onlyOwner {
        users[msg.sender].lastCheckIn = block.timestamp;
        emit CheckIn(msg.sender, users[msg.sender].lastCheckIn);
    }

    function updateBeneficiaries(
        address payable[] calldata _beneficiaries,
        uint256[] calldata _allocations
    ) external onlyOwner {
        require(
            _beneficiaries.length == _allocations.length,
            "Mismatched input lengths"
        );
        uint256 totalAllocation;

        delete users[msg.sender].beneficiaries;
        for (uint256 i = 0; i < _beneficiaries.length; i++) {
            users[msg.sender].beneficiaries.push(_beneficiaries[i]);
            users[msg.sender].allocations[_beneficiaries[i]] = _allocations[i];
            totalAllocation += _allocations[i];
        }
        require(totalAllocation == 100, "Total allocation must be 100%");
        emit BeneficiariesUpdated(msg.sender);
    }

    function executeTransfer(address userAddress) public {
        User storage user = users[userAddress];
        require(
            block.timestamp > user.lastCheckIn + user.inactivityPeriod,
            "Owner is still active"
        );
        uint256 contractBalance = user.balance;
        require(contractBalance > 0, "No funds to distribute");

        uint256 fee = (contractBalance * FEE_PERCENTAGE) / 10000;
        payable(feeReceiver).transfer(fee);
        contractBalance -= fee;

        for (uint256 i = 0; i < user.beneficiaries.length; i++) {
            uint256 amount = (contractBalance *
                user.allocations[user.beneficiaries[i]]) / 100;
            if (amount > 0) {
                user.beneficiaries[i].transfer(amount);
                emit FundsDistributed(
                    user.owner,
                    user.beneficiaries[i],
                    amount
                );
            }
        }
        user.balance = 0;
    }

    function depositFunds() external payable onlyOwner {
        require(users[msg.sender].owner != address(0), "User not registered");
        require(msg.value > 0, "Must send some ETH");
        users[msg.sender].balance += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    function withdraw() external onlyOwner {
        uint256 contractBalance = users[msg.sender].balance;
        require(contractBalance > 0, "No funds to withdraw");
        payable(msg.sender).transfer(contractBalance);
        users[msg.sender].balance = 0;
        emit Withdrawn(msg.sender, contractBalance);
    }

    function updateFeeReceiver(address newFeeReceiver) external onlyAdmin {
        feeReceiver = newFeeReceiver;
        emit FeeReceiverUpdated(newFeeReceiver);
    }

    function deposit() external payable onlyOwner {
        require(users[msg.sender].owner != address(0), "User not registered");
        require(msg.value > 0, "Must send some ETH");
        users[msg.sender].balance += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    function checkUpkeep(
        bytes calldata
    )
        external
        view
        override
        returns (bool upkeepNeeded, bytes memory performData)
    {
        address[] memory expiredUsers = new address[](1);
        uint256 count = 0;

        for (uint256 i = 0; i < expiredUsers.length; i++) {
            if (
                block.timestamp >
                users[expiredUsers[i]].lastCheckIn +
                    users[expiredUsers[i]].inactivityPeriod &&
                users[expiredUsers[i]].balance > 0
            ) {
                expiredUsers[count] = expiredUsers[i];
                count++;
            }
        }
        upkeepNeeded = count > 0;
        performData = abi.encode(expiredUsers);
    }

    function performUpkeep(bytes calldata performData) external override {
        address[] memory expiredUsers = abi.decode(performData, (address[]));
        for (uint256 i = 0; i < expiredUsers.length; i++) {
            executeTransfer(expiredUsers[i]);
        }
    }

    receive() external payable {
        users[msg.sender].balance += msg.value;
    }
}
