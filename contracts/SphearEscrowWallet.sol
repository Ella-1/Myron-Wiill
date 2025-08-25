// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract SphearEscrowWallet is ReentrancyGuard, Ownable {
    // Struct to store escrow details
    struct Escrow {
        address buyer;
        address seller;
        uint256 amount;
        address token; // Address of ERC20 token (0x0 for ETH)
        uint256 expiry; // Expiration timestamp
        bool released;
        bool refunded;
        bool disputed;
    }

    // Mapping to store escrows by ID
    mapping(uint256 => Escrow) public escrows;
    uint256 public escrowCount;

    // Fee: 1% (100 basis points = 1%)
    uint256 public constant FEE_BASIS_POINTS = 100;
    uint256 public constant BASIS_POINTS = 10000;

    // Events
    event EscrowCreated(uint256 indexed escrowId, address buyer, address seller, uint256 amount, address token, uint256 expiry);
    event EscrowReleased(uint256 indexed escrowId, uint256 amount, uint256 fee);
    event EscrowRefunded(uint256 indexed escrowId);
    event EscrowDisputed(uint256 indexed escrowId);
    event EscrowClaimed(uint256 indexed escrowId);

    constructor() Ownable() {}

    // Create escrow (buyer deposits funds)
    function createEscrow(address _seller, uint256 _amount, address _token, uint256 _duration) external payable nonReentrant {
        require(_seller != address(0), "Invalid seller address");
        require(_amount > 0, "Amount must be greater than 0");
        require(_duration >= 1 days, "Duration must be at least 1 day");

        uint256 escrowId = escrowCount++;
        escrows[escrowId] = Escrow({
            buyer: msg.sender,
            seller: _seller,
            amount: _amount,
            token: _token,
            expiry: block.timestamp + _duration,
            released: false,
            refunded: false,
            disputed: false
        });

        // Transfer funds to escrow
        if (_token == address(0)) {
            require(msg.value == _amount, "Incorrect ETH amount sent");
        } else {
            IERC20(_token).transferFrom(msg.sender, address(this), _amount);
        }

        emit EscrowCreated(escrowId, msg.sender, _seller, _amount, _token, block.timestamp + _duration);
    }

    // Release funds to seller (buyer calls)
    function releaseEscrow(uint256 _escrowId) external nonReentrant {
        Escrow storage escrow = escrows[_escrowId];
        require(msg.sender == escrow.buyer, "Only buyer can release");
        require(!escrow.released, "Already released");
        require(!escrow.refunded, "Already refunded");
        require(!escrow.disputed, "Escrow disputed");

        escrow.released = true;
        uint256 fee = (escrow.amount * FEE_BASIS_POINTS) / BASIS_POINTS;
        uint256 sellerAmount = escrow.amount - fee;

        // Transfer fee to owner and amount to seller
        if (escrow.token == address(0)) {
            payable(owner()).transfer(fee);
            payable(escrow.seller).transfer(sellerAmount);
        } else {
            IERC20(escrow.token).transfer(owner(), fee);
            IERC20(escrow.token).transfer(escrow.seller, sellerAmount);
        }

        emit EscrowReleased(_escrowId, sellerAmount, fee);
    }

    // Refund funds to buyer (admin or seller in dispute/cancellation)
    function refundEscrow(uint256 _escrowId) external nonReentrant {
        Escrow storage escrow = escrows[_escrowId];
        require(msg.sender == owner() || msg.sender == escrow.seller, "Only admin or seller can refund");
        require(!escrow.released, "Already released");
        require(!escrow.refunded, "Already refunded");

        escrow.refunded = true;

        // Refund full amount to buyer (no fee)
        if (escrow.token == address(0)) {
            payable(escrow.buyer).transfer(escrow.amount);
        } else {
            IERC20(escrow.token).transfer(escrow.buyer, escrow.amount);
        }

        emit EscrowRefunded(_escrowId);
    }

    // Dispute escrow (buyer calls)
    function disputeEscrow(uint256 _escrowId) external {
        Escrow storage escrow = escrows[_escrowId];
        require(msg.sender == escrow.buyer, "Only buyer can dispute");
        require(!escrow.released, "Already released");
        require(!escrow.refunded, "Already refunded");
        require(!escrow.disputed, "Already disputed");

        escrow.disputed = true;
        emit EscrowDisputed(_escrowId);
    }

    // Seller claims funds after expiry (if no dispute or release)
    function claimEscrow(uint256 _escrowId) external nonReentrant {
        Escrow storage escrow = escrows[_escrowId];
        require(msg.sender == escrow.seller, "Only seller can claim");
        require(!escrow.released, "Already released");
        require(!escrow.refunded, "Already refunded");
        require(!escrow.disputed, "Escrow disputed");
        require(block.timestamp >= escrow.expiry, "Escrow not expired");

        escrow.released = true;
        uint256 fee = (escrow.amount * FEE_BASIS_POINTS) / BASIS_POINTS;
        uint256 sellerAmount = escrow.amount - fee;

        // Transfer fee to owner and amount to seller
        if (escrow.token == address(0)) {
            payable(owner()).transfer(fee);
            payable(escrow.seller).transfer(sellerAmount);
        } else {
            IERC20(escrow.token).transfer(owner(), fee);
            IERC20(escrow.token).transfer(escrow.seller, sellerAmount);
        }

        emit EscrowClaimed(_escrowId);
    }

    // Emergency withdraw (owner only, for stuck funds)
    function emergencyWithdraw(address _token, uint256 _amount) external onlyOwner {
        if (_token == address(0)) {
            payable(owner()).transfer(_amount);
        } else {
            IERC20(_token).transfer(owner(), _amount);
        }
    }
}