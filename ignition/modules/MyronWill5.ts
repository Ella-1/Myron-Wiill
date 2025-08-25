import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const MyronWillModule = buildModule("MyronWill5", (m) => {
    const MyronWill  = m.contract("MyronWill5", ["0x8b41E2081587535892Cae7F2503E63e9bA65e68e"]);

    return {MyronWill};
});

module.exports = MyronWillModule;