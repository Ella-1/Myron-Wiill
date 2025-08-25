import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const EscroWalletlModule = buildModule("SphearEscrowWallet", (m) => {
    const EscroWallet  = m.contract("SphearEscrowWallet");

    return { EscroWallet };
});

module.exports = EscroWalletlModule;