# Cairn Protocol

Permissionless, non-custodial ERC-4626 USDC yield vault on Base Mainnet (Chain ID 8453). Deposited USDC is supplied to Aave V3 for lending yield, while depositor points accrue in real time on-chain.

- **App:** https://cairnprotocol.tech
- **DeFiLlama:** https://defillama.com/protocol/cairn

## Deployed Contracts — Base Mainnet

| Contract | Address |
| --- | --- |
| Cairn Vault (`cUSDC`, ERC-4626) | `0x551D70568c4D500598c809b5C1EF8372152e4D6d` |
| Underlying Asset (USDC) | `0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913` |
| Revenue Vault | `0x68202C56742CAb358f687BB32d5d10d45713d78B` |

## Protocol Mechanics

**ERC-4626 vault accounting.** Depositing USDC mints `cUSDC` shares representing a proportional claim on the vault's assets (`totalAssets()` = idle USDC + aUSDC held by the vault). Withdrawing or redeeming burns shares and returns USDC.

**Aave V3 yield routing.** Idle USDC is automatically supplied to Aave V3 (`0xA238Dd80C259a72e81d7e4664a9801593F98d1c5`), receiving `aUSDC` (`0x4e65fE4DbA92790696d040ac24Aa414708F5c0AB`). Lending yield comes from interest paid by Aave V3 borrowers and is variable.

**Fees.** A 0.5% fee (50 bps) is charged on deposits and withdrawals and routed to the Revenue Vault. Fee sharing redistributes existing fees among participants; it does not create new wealth and is separate from Aave V3 lending interest.

**On-chain points.** Points accrue every second based on position size and duration, with no off-chain accounting:

| Tier | Position size | Points multiplier |
| --- | --- | --- |
| Base | Any amount | 1× |
| Tier 1 | 100+ USDC | 1.5× |
| Tier 2 | 1,000+ USDC | 2× |
| Tier 3 | 10,000+ USDC | 3× |

- **Early bonus:** 2× multiplier through **February 2027**, stacking with the tier multiplier for early depositors.
- **Referrals:** Referrers earn bonus points equal to 10% of referred deposits, recorded in points rather than USDC.
- Tier multipliers and referral bonuses affect points only. They do not increase lending interest or guarantee any payout.

## Development

Built with [Foundry](https://book.getfoundry.sh/). Solidity `^0.8.24`; OpenZeppelin Upgradeable contracts.

```bash
forge install
forge build
forge test
```

`foundry.toml` defines `src = "src"`, `out = "out"`, and `libs = ["lib"]`. Remappings for `@openzeppelin/contracts/` and `@openzeppelin/contracts-upgradeable/` are in `remappings.txt`. Tests fork Base Mainnet via `vm.createSelectFork("https://mainnet.base.org")`, so a fork-capable RPC endpoint is required to run `forge test`.

## Roadmap

- [x] Open-source vault contract and Foundry test suite
- [x] Base Mainnet deployment
- [x] DeFiLlama listing
- [ ] Public technical documentation
- [ ] Independent security audits
- [ ] Improved risk monitoring
- [ ] Community-driven upgrades and governance

## Risk Disclosure

Cairn is experimental smart contract software. Depositing USDC involves risk, including:

- **Variable lending rates:** Aave V3 interest rates fluctuate with pool utilization and can fall close to zero.
- **Smart contract risk:** Bugs in Cairn, Aave V3, or their dependencies could result in partial or total loss of funds. The vault is upgradeable, and the owner can replace the implementation.
- **Stablecoin depeg risk:** USDC may trade below $1.00 even if the number of tokens held by the vault does not change.
- **Liquidity and withdrawal risk:** If Aave V3 has insufficient liquid USDC (high utilization, supply caps, or a paused/frozen reserve), withdrawals may revert or be delayed. Vault withdrawals are also subject to the contract's controller/origin checks and may revert for some callers.
- **Points disclaimer:** Points are an on-chain accounting mechanism for loyalty and tier tracking. They are not a token, do not represent a claim on vault assets, do not guarantee financial returns, and do not guarantee an airdrop or future token.

Nothing in this repository or on cairnprotocol.tech constitutes financial, legal, or investment advice. Use at your own risk.

## License

MIT — see [LICENSE](LICENSE).
