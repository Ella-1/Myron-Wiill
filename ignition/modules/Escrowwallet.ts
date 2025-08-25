import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const EscroWalletlModule = buildModule("EscrowWallet", (m) => {
    const EscroWallet  = m.contract("EscrowWallet");

    return { EscroWallet };
});

module.exports = EscroWalletlModule;