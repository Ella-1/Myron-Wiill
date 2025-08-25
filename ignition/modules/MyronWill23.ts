import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

const MyronWillModule = buildModule("MyronWill23", (m) => {
    const MyronWill  = m.contract("MyronWill23", ["0xAe2530234f4195778ef6B673ED0bDd17ad9D8C3e", "0xAe2530234f4195778ef6B673ED0bDd17ad9D8C3e"]);

    return {MyronWill};
});

module.exports = MyronWillModule;