import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const MyronWillModule = buildModule("MyronWill20", (m) => {
    const MyronWill  = m.contract("MyronWill20", ["0xAe2530234f4195778ef6B673ED0bDd17ad9D8C3e"]);

    return {MyronWill};
});

module.exports = MyronWillModule;