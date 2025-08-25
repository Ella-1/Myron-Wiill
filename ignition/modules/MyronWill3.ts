import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const MyronWillModule = buildModule("MyronWill3", (m) => {
    const MyronWill  = m.contract("MyronWill3");

    return {MyronWill};
});

module.exports = MyronWillModule;