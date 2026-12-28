# Myron Will smart contracts

Smart contracts for a crypto will. An owner deposits funds and names beneficiaries. If the owner stops checking in for a set period, the funds can be shared between those beneficiaries.

## What it does

- Create more than one will per wallet
- Name several beneficiaries, with shares that must add up to 100%
- Check in to reset the inactivity timer
- Deposit, withdraw, activate or deactivate a will
- Send each beneficiary their share, minus a 1.1% fee, once the inactivity period has passed

## Built with

Solidity, Hardhat and TypeScript

## Run it

Create a file called `.env` with your own values for:

```
PRIVATE_KEY=
```

Then run:

```bash
npm install
npx hardhat compile
```

## Note

`contracts/myronwill23.sol` is the latest version. The other numbered files are earlier versions. In this version an admin starts the transfer after the inactivity period.

The contracts were deployed to test networks, including Monad testnet. They have not been audited, so do not use them with real money.
