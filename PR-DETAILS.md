## Overview

This pull request implements a complete blue carbon marketplace system for seagrass meadow protection with on-chain MRV (Measurement, Reporting, and Verification) and automatic disturbance-based credit clawbacks.

## Motivation

Seagrass meadows sequester carbon 40x faster than terrestrial forests but lack transparent tracking and enforcement mechanisms. This system provides verifiable carbon credits with real-time integrity monitoring.

## Changes

### New Smart Contracts

#### 1. Seagrass Plot Registry (`seagrass-plot-registry.clar`)

**Purpose**: Manages registration and tracking of seagrass meadow plots.

**Key Features**:
- Register plots with GPS coordinates, area, and species composition
- Track density scores and coverage percentages over time
- Multi-manager authorization system for plot management
- Species catalog with carbon sequestration rates
- Plot verification and status management
- Owner-based plot indexing

**Functions** (305 lines):
- `register-plot`: Register new seagrass plot with full metadata
- `update-plot-density`: Update density measurements
- `update-plot-coverage`: Update coverage percentages
- `add-plot-manager`: Authorize additional plot managers
- `verify-plot`: Admin verification of plot authenticity
- `register-species`: Add species to the catalog
- Read-only accessors for plot and species data

#### 2. Blue Carbon MRV (`blue-carbon-mrv.clar`)

**Purpose**: Handles carbon credit issuance through oracle-validated measurements.

**Key Features**:
- Oracle-based measurement submission system
- Biomass and soil carbon tracking
- Satellite imagery and field survey validation
- Credit issuance with time-locked periods
- Credit transfer capabilities
- Oracle reputation management
- Audit trail for all measurements

**Functions** (350 lines):
- `submit-measurement`: Oracles submit carbon measurements
- `verify-measurement`: Admin verifies submitted measurements
- `issue-credits`: Issue credits based on verified measurements
- `transfer-credits`: Transfer credits between holders
- `authorize-oracle`: Add authorized data providers
- `revoke-oracle`: Remove oracle authorization
- `update-oracle-reputation`: Manage oracle reliability scores

#### 3. Disturbance Slashing (`disturbance-slashing.clar`)

**Purpose**: Implements automatic credit clawback upon environmental damage.

**Key Features**:
- Multi-type disturbance reporting (anchor scars, eutrophication, dredging, disease, storms)
- Severity-based slashing percentages (10%, 30%, 60%, 100%)
- Proportional slashing based on affected area
- Reporter authorization and reputation tracking
- Verification workflow for disturbance events
- Historical slash tracking per plot and holder

**Functions** (381 lines):
- `submit-disturbance-report`: Report environmental damage
- `verify-disturbance-report`: Verify reported disturbances
- `execute-slash`: Execute credit clawback
- `authorize-reporter`: Add authorized reporters
- `calculate-potential-slash`: Preview slash amounts
- `update-report-severity`: Adjust severity ratings

### Configuration Updates

- `Clarinet.toml`: Added all three contracts with proper configuration
- `package.json`: Maintained testing infrastructure
- Test files generated for all contracts

## Technical Details

**Language**: Clarity (Stacks blockchain)
**Total Lines of Code**: 1,036 lines across 3 contracts
**Framework**: Clarinet v2.0+
**Line Endings**: LF (Unix-style)
**Validation**: All contracts pass `clarinet check` ✓

### Data Structures

**Plot Registry**:
- Coordinate validation: ±180° latitude/longitude (scaled by 10^6)
- Density/coverage: 0-100% range validation
- Support for up to 100 plots per owner

**MRV System**:
- Credit conversion: 1 tonne CO2e = 1000 credits
- Measurement validity: ~10 days (1440 blocks)
- Credit lock period: ~30 days (4320 blocks)

**Slashing System**:
- Report validity: ~20 days (2880 blocks)
- 5 disturbance types with 4 severity levels
- Historical tracking of up to 20 slash events per holder/plot

## Security Considerations

- Owner-only administrative functions
- Oracle authorization requirements
- Manager-based access control for plot updates
- Time-locked credit transfers
- Measurement expiration to prevent stale data
- Disturbance report verification workflow

## Testing

Test scaffolding created for all contracts:
- `tests/seagrass-plot-registry.test.ts`
- `tests/blue-carbon-mrv.test.ts`
- `tests/disturbance-slashing.test.ts`

## Future Enhancements

- Cross-contract integration between registry, MRV, and slashing
- Automated oracle feeds from satellite providers
- DAO-based governance for parameter adjustments
- NFT-based plot ownership certificates
- Integration with carbon market trading platforms

## Deployment Notes

1. Deploy contracts in order: Registry → MRV → Slashing
2. Register species before plot registration
3. Authorize oracles before accepting measurements
4. Authorize reporters before disturbance monitoring
5. Configure admin addresses for production

## Impact

This system enables:
- Transparent blue carbon markets with verifiable credits
- Real-time monitoring and enforcement of seagrass protection
- Incentive alignment between conservation and carbon offsetting
- Scalable infrastructure for coastal carbon credit programs
