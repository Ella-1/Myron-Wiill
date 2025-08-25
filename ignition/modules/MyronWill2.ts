import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const MyronWillModule = buildModule("MyronWill2", (m) => {
    const MyronWill  = m.contract("MyronWill2");

    return {MyronWill};
});

module.exports = MyronWillModule;