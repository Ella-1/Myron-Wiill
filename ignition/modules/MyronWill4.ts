import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const MyronWillModule = buildModule("MyronWill4", (m) => {
    const MyronWill  = m.contract("MyronWill4", ["0x8b41E2081587535892Cae7F2503E63e9bA65e68e"]);

    return {MyronWill};
});

module.exports = MyronWillModule;