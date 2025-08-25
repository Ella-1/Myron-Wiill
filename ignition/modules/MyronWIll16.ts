import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const MyronWillModule = buildModule("MyronWill16", (m) => {
    const MyronWill  = m.contract("MyronWill16", ["0xAe2530234f4195778ef6B673ED0bDd17ad9D8C3e"]);

    return {MyronWill};
});

module.exports = MyronWillModule;