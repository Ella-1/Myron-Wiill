import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const MyronWillModule = buildModule("MyronWill", (m) => {
    const MyronWill  = m.contract("MyronWill");

    return {MyronWill};
});

module.exports = MyronWillModule;