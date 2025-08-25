// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@chainlink/contracts/src/v0.8/automation/interfaces/AutomationCompatibleInterface.sol";

contract MyronWill13 is AutomationCompatibleInterface {
    struct Will {
        uint256 willId;
        uint256 lastCheckIn;
        uint256 inactivityPeriod;
        address payable[] beneficiaries;
        mapping(address => uint256) allocations;
        uint256 balance;
        bool active;
    }

    mapping(address => Will[]) public userWills;
    mapping(uint256 => address) public willOwners; // Track will owners by willId

    address public feeReceiver;
    uint256 public constant FEE_PERCENTAGE = 110; // 1.1% (scaled by 10000)
    uint256 private nextWillId = 1;

    event CheckIn(address indexed owner, uint256 willId, uint256 timestamp);
    event FundsDistributed(address indexed owner, uint256 willId, address indexed beneficiary, uint256 amount);
    event BeneficiariesUpdated(address indexed owner, uint256 willId);
    event Withdrawn(address indexed owner, uint256 willId, uint256 amount);
    event WillCreated(address indexed owner, uint256 willId, uint256 inactivityPeriod);
    event FeeReceiverUpdated(address indexed newFeeReceiver);
    event Deposited(address indexed owner, uint256 willId, uint256 amount);

    modifier onlyWillOwner(uint256 willId) {
        require(willOwners[willId] == msg.sender, "Not the owner of this will");
        _;
    }

    modifier onlyAdmin() {
        require(msg.sender == feeReceiver, "Not the admin");
        _;
    }

    constructor(address _feeReceiver) {
        feeReceiver = _feeReceiver;
    }

    function createWill(uint256 _inactivityPeriod) external {
        Will storage newWill = userWills[msg.sender].push();
        newWill.willId = nextWillId;
        newWill.lastCheckIn = block.timestamp;
        newWill.inactivityPeriod = _inactivityPeriod;
        newWill.active = true;

        willOwners[nextWillId] = msg.sender;
        emit WillCreated(msg.sender, nextWillId, _inactivityPeriod);
        nextWillId++;
    }

    function checkIn(uint256 willId) external onlyWillOwner(willId) {
        Will storage will = _getWill(msg.sender, willId);
        will.lastCheckIn = block.timestamp;
        emit CheckIn(msg.sender, willId, block.timestamp);
    }

    function updateBeneficiaries(
        uint256 willId,
        address payable[] calldata _beneficiaries,
        uint256[] calldata _allocations
    ) external onlyWillOwner(willId) {
        require(_beneficiaries.length == _allocations.length, "Mismatched input lengths");

        Will storage will = _getWill(msg.sender, willId);
        uint256 totalAllocation;

        delete will.beneficiaries;
        for (uint256 i = 0; i < _beneficiaries.length; i++) {
            will.beneficiaries.push(_beneficiaries[i]);
            will.allocations[_beneficiaries[i]] = _allocations[i];
            totalAllocation += _allocations[i];
        }
        require(totalAllocation == 100, "Total allocation must be 100%");
        emit BeneficiariesUpdated(msg.sender, willId);
    }

    function executeTransfer(uint256 willId) public {
        address userAddress = willOwners[willId];
        Will storage will = _getWill(userAddress, willId);

        require(block.timestamp > will.lastCheckIn + will.inactivityPeriod, "Owner is still active");
        require(will.balance > 0, "No funds to distribute");

        uint256 fee = (will.balance * FEE_PERCENTAGE) / 10000;
        payable(feeReceiver).transfer(fee);
        uint256 remainingBalance = will.balance - fee;

        for (uint256 i = 0; i < will.beneficiaries.length; i++) {
            uint256 amount = (remainingBalance * will.allocations[will.beneficiaries[i]]) / 100;
            if (amount > 0) {
                will.beneficiaries[i].transfer(amount);
                emit FundsDistributed(userAddress, willId, will.beneficiaries[i], amount);
            }
        }
        will.balance = 0;
        will.active = false;
    }

    function depositFunds(uint256 willId) external payable onlyWillOwner(willId) {
        require(msg.value > 0, "Must send some ETH");
        Will storage will = _getWill(msg.sender, willId);
        will.balance += msg.value;
        emit Deposited(msg.sender, willId, msg.value);
    }

    function withdraw(uint256 willId) external onlyWillOwner(willId) {
        Will storage will = _getWill(msg.sender, willId);
        require(will.balance > 0, "No funds to withdraw");

        uint256 amount = will.balance;
        payable(msg.sender).transfer(amount);
        will.balance = 0;

        emit Withdrawn(msg.sender, willId, amount);
    }

    function updateFeeReceiver(address newFeeReceiver) external onlyAdmin {
        feeReceiver = newFeeReceiver;
        emit FeeReceiverUpdated(newFeeReceiver);
    }

    function checkUpkeep(bytes calldata) external view override returns (bool upkeepNeeded, bytes memory performData) {
        uint256[] memory expiredWillIds = new uint256[](nextWillId);
        uint256 count = 0;

        for (uint256 i = 1; i < nextWillId; i++) {
            address userAddress = willOwners[i];
            if (userAddress != address(0)) {
                Will storage will = _getWill(userAddress, i);
                if (will.active && block.timestamp > will.lastCheckIn + will.inactivityPeriod && will.balance > 0) {
                    expiredWillIds[count] = i;
                    count++;
                }
            }
        }

        if (count > 0) {
            upkeepNeeded = true;
            performData = abi.encode(expiredWillIds);
        }
    }

    function performUpkeep(bytes calldata performData) external override {
        uint256[] memory expiredWillIds = abi.decode(performData, (uint256[]));
        for (uint256 i = 0; i < expiredWillIds.length; i++) {
            executeTransfer(expiredWillIds[i]);
        }
    }

    receive() external payable {
        revert("Direct deposits not allowed");
    }

    function _getWill(address user, uint256 willId) internal view returns (Will storage) {
        Will[] storage wills = userWills[user];
        for (uint256 i = 0; i < wills.length; i++) {
            if (wills[i].willId == willId) {
                return wills[i];
            }
        }
        revert("Will not found");
    }
}
